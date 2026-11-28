import asyncio
import ipaddress
import logging
import time
from dataclasses import dataclass
from urllib.parse import urlparse
from ..models.subtitle import StartRequest, SubtitleSegment

log = logging.getLogger("chbp.subtitle")
MOCK_LINES = [
    "Bienvenue sur CHBP",
    "Test du système de sous-titrage",
    "Le moteur fonctionne correctement",
]


@dataclass
class WorkerState:
    request: StartRequest
    task: asyncio.Task
    status: str = "starting"
    sequence: int = 0
    error: str | None = None


class ChannelWorkerRegistry:
    def __init__(self, settings, hub, ffmpeg, transcription, translation):
        self.settings, self.hub, self.ffmpeg = settings, hub, ffmpeg
        self.transcription, self.translation, self.workers = (
            transcription,
            translation,
            {},
        )

    def validate_url(self, url: str | None):
        # Mock mode never opens the supplied URL; it is safe to ignore it.
        if self.settings.mock_subtitles:
            return
        parsed = urlparse(url or "")
        if (
            parsed.scheme not in {"http", "https"}
            or not parsed.hostname
            or not parsed.path.lower().endswith(".m3u8")
        ):
            raise ValueError("invalid HLS URL")
        if parsed.hostname.lower() not in self.settings.allowed_hosts:
            if not self.settings.allow_public_hls_streams:
                raise ValueError("stream host is not allowed")
            try:
                address = ipaddress.ip_address(parsed.hostname)
            except ValueError:
                address = None
            if address is not None and not address.is_global:
                raise ValueError("private stream addresses are not allowed")

    async def start(self, request: StartRequest):
        self.validate_url(request.stream_url)
        existing = self.workers.get(request.channel_id)
        if existing and not existing.task.done():
            return existing, False
        task = asyncio.create_task(
            self._run(request), name=f"subtitle-{request.channel_id}"
        )
        state = WorkerState(request, task)
        self.workers[request.channel_id] = state
        log.info("[SUBTITLE] worker started channel=%s", request.channel_id)
        return state, True

    async def stop(self, channel_id: str) -> bool:
        state = self.workers.pop(channel_id, None)
        if not state:
            return False
        state.task.cancel()
        try:
            await state.task
        except asyncio.CancelledError:
            pass
        return True

    async def shutdown(self):
        await asyncio.gather(*(self.stop(x) for x in list(self.workers)))

    async def _emit(self, state, text, source, start_ms, end_ms):
        state.sequence += 1
        texts = await self.translation.translate(
            text, source, state.request.target_languages
        )
        await self.hub.broadcast(
            SubtitleSegment(
                channel_id=state.request.channel_id,
                sequence=state.sequence,
                source_language=source,
                start_ms=start_ms,
                end_ms=end_ms,
                texts=texts,
            )
        )

    async def _run(self, request):
        state = self.workers[request.channel_id]
        state.status = "running"
        started = time.monotonic()
        try:
            if self.settings.mock_subtitles:
                while True:
                    text = MOCK_LINES[state.sequence % len(MOCK_LINES)]
                    start = int((time.monotonic() - started) * 1000)
                    await self._emit(state, text, "fr", start, start + 1900)
                    await asyncio.sleep(self.settings.mock_interval_seconds)
            else:
                async for pcm in self.ffmpeg.chunks(request.stream_url):
                    transcript = await self.transcription.transcribe(
                        pcm, request.source_language
                    )
                    if transcript:
                        start = int((time.monotonic() - started) * 1000)
                        await self._emit(
                            state,
                            transcript.text,
                            transcript.language,
                            start,
                            start + self.settings.audio_chunk_seconds * 1000,
                        )
        except asyncio.CancelledError:
            raise
        except Exception as exc:
            state.status, state.error = "error", str(exc)
            log.exception("[SUBTITLE] worker failed channel=%s", request.channel_id)
