import asyncio
from fastapi.testclient import TestClient
from app.main import app
from app.models.subtitle import SubtitleSegment
from app.services.translation_service import NoOpTranslationEngine


def test_subtitle_serialization():
    value = SubtitleSegment(
        channel_id="rtnc",
        sequence=1,
        source_language="fr",
        start_ms=10,
        end_ms=20,
        texts={"fr": "Bonsoir", "en": None},
    )
    assert value.model_dump(mode="json")["texts"]["en"] is None


def test_health_and_invalid_channel():
    with TestClient(app) as client:
        health = client.get("/api/v1/health")
        assert health.status_code == 200
        assert health.json()["status"] in {"ok", "degraded"}
        assert client.get("/api/v1/subtitles/status/missing").status_code == 404


def test_worker_is_shared_and_stops():
    with TestClient(app) as client:
        body = {
            "channel_id": "rtnc",
            "source_language": "auto",
            "target_languages": ["fr", "en", "ru"],
        }
        first = client.post("/api/v1/subtitles/start", json=body)
        second = client.post("/api/v1/subtitles/start", json=body)
        assert first.status_code == second.status_code == 200
        assert second.json()["already_running"] is True
        assert (
            client.post(
                "/api/v1/subtitles/stop", json={"channel_id": "rtnc"}
            ).status_code
            == 200
        )


def test_invalid_hls_url_in_real_mode():
    with TestClient(app) as client:
        registry = app.state.registry
        registry.settings.mock_subtitles = False
        response = client.post(
            "/api/v1/subtitles/start",
            json={"channel_id": "bad", "stream_url": "file:///secret.m3u8"},
        )
        assert response.status_code == 422
        registry.settings.mock_subtitles = True


def test_translation_fallback():
    result = asyncio.run(
        NoOpTranslationEngine().translate("Bonjour", "fr", ["fr", "en", "ru"])
    )
    assert result == {"fr": "Bonjour", "en": None, "ru": None}


def test_websocket_broadcast():
    with TestClient(app) as client:
        with client.websocket_connect("/ws/subtitles/rtnc") as socket:
            client.post("/api/v1/subtitles/start", json={"channel_id": "rtnc"})
            payload = socket.receive_json()
            assert payload["type"] == "subtitle"
            assert payload["channel_id"] == "rtnc"
            client.post("/api/v1/subtitles/stop", json={"channel_id": "rtnc"})
