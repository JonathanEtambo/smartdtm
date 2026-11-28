"""Entrypoint WSGI léger pour tester CHBP sur PythonAnywhere.

Ce mode ne lance pas FFmpeg/Whisper et ne fournit pas de WebSocket. Il simule
les segments de sous-titres et les expose par polling HTTP.
"""

from __future__ import annotations

import os
import re
import threading
import time
from datetime import datetime, timezone
from hmac import compare_digest

from flask import Flask, jsonify, request
from pydantic import ValidationError

from app.models.subtitle import StartRequest, StopRequest


MOCK_LINES = (
    "Bienvenue sur CHBP",
    "Test du système de sous-titrage",
    "Le moteur fonctionne correctement",
)
CHANNEL_PATTERN = re.compile(r"^[A-Za-z0-9_.:-]{1,128}$")


def create_app() -> Flask:
    app = Flask(__name__)
    app.config["JSON_SORT_KEYS"] = False
    started_at = time.monotonic()
    channels: dict[str, dict] = {}
    lock = threading.Lock()

    def authorized() -> bool:
        expected = os.getenv("CHBP_API_TOKEN", "")
        if not expected:
            return os.getenv("APP_ENV", "development") != "production"
        supplied = request.headers.get("Authorization", "")
        if supplied.lower().startswith("bearer "):
            supplied = supplied[7:]
        return compare_digest(expected, supplied)

    @app.after_request
    def security_headers(response):
        response.headers["Cache-Control"] = "no-store"
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        return response

    @app.get("/")
    def index():
        return jsonify(
            service="CHBP Subtitle Engine",
            framework="Flask",
            mode="pythonanywhere-test",
            websocket=False,
        )

    @app.get("/api/v1/health")
    def health():
        return jsonify(
            status="ok",
            framework="flask",
            mock=True,
            websocket=False,
            uptime_seconds=int(time.monotonic() - started_at),
        )

    @app.get("/api/v1/channels")
    def list_channels():
        with lock:
            result = [dict(channel_id=key, **value) for key, value in channels.items()]
        return jsonify(result)

    @app.post("/api/v1/subtitles/start")
    def start_subtitles():
        if not authorized():
            return jsonify(error="unauthorized"), 401
        try:
            body = StartRequest.model_validate(request.get_json(silent=True) or {})
        except ValidationError as exc:
            return jsonify(error="validation_error", details=exc.errors(include_url=False)), 422
        now = time.monotonic()
        with lock:
            already_running = body.channel_id in channels
            channels.setdefault(
                body.channel_id,
                {
                    "status": "running",
                    "sequence": 0,
                    "started_at": now,
                    "target_languages": body.target_languages,
                },
            )
        return jsonify(
            success=True,
            channel_id=body.channel_id,
            status="running",
            already_running=already_running,
        )

    @app.post("/api/v1/subtitles/stop")
    def stop_subtitles():
        if not authorized():
            return jsonify(error="unauthorized"), 401
        try:
            body = StopRequest.model_validate(request.get_json(silent=True) or {})
        except ValidationError as exc:
            return jsonify(error="validation_error", details=exc.errors(include_url=False)), 422
        with lock:
            removed = channels.pop(body.channel_id, None)
        if removed is None:
            return jsonify(error="channel worker not found"), 404
        return jsonify(success=True, channel_id=body.channel_id, status="stopped")

    @app.get("/api/v1/subtitles/status/<channel_id>")
    def subtitle_status(channel_id: str):
        if not CHANNEL_PATTERN.fullmatch(channel_id):
            return jsonify(error="invalid channel"), 422
        with lock:
            state = channels.get(channel_id)
            if state is None:
                return jsonify(error="channel worker not found"), 404
            result = dict(channel_id=channel_id, **state)
        return jsonify(result)

    @app.get("/api/v1/subtitles/poll/<channel_id>")
    def poll_subtitle(channel_id: str):
        if not CHANNEL_PATTERN.fullmatch(channel_id):
            return jsonify(error="invalid channel"), 422
        after = request.args.get("after", "0")
        try:
            after_sequence = max(0, int(after))
        except ValueError:
            return jsonify(error="after must be an integer"), 422
        with lock:
            state = channels.get(channel_id)
            if state is None:
                return jsonify(error="channel worker not found"), 404
            elapsed = max(0.0, time.monotonic() - state["started_at"])
            sequence = int(elapsed // 2) + 1
            state["sequence"] = sequence
            languages = tuple(state["target_languages"])
        if sequence <= after_sequence:
            return jsonify(segment=None, sequence=sequence)
        text = MOCK_LINES[(sequence - 1) % len(MOCK_LINES)]
        start_ms = (sequence - 1) * 2000
        texts = {language: text if language == "fr" else None for language in languages}
        return jsonify(
            segment={
                "type": "subtitle",
                "channel_id": channel_id,
                "sequence": sequence,
                "source_language": "fr",
                "start_ms": start_ms,
                "end_ms": start_ms + 1900,
                "created_at": datetime.now(timezone.utc).isoformat(),
                "texts": texts,
            },
            sequence=sequence,
        )

    return app


app = create_app()
application = app


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)
