import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from .api import channels, health, subtitles
from .config.settings import get_settings
from .services.channel_worker_service import ChannelWorkerRegistry
from .services.ffmpeg_service import FfmpegService
from .services.transcription_service import FasterWhisperTranscriptionEngine
from .services.translation_service import LibreTranslateEngine, NoOpTranslationEngine
from .websocket.subtitle_socket import SubtitleHub

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")


@asynccontextmanager
async def lifespan(app: FastAPI):
    settings = get_settings()
    hub = SubtitleHub()
    asr = (
        None
        if settings.mock_subtitles
        else FasterWhisperTranscriptionEngine(
            settings.whisper_model,
            settings.whisper_device,
            settings.whisper_compute_type,
        )
    )
    translation = (
        LibreTranslateEngine(
            settings.translation_url,
            api_key=settings.translation_api_key,
            timeout_seconds=settings.translation_timeout_seconds,
        )
        if settings.enable_translation
        else NoOpTranslationEngine()
    )
    app.state.settings, app.state.hub = settings, hub
    app.state.registry = ChannelWorkerRegistry(
        settings,
        hub,
        FfmpegService(settings.ffmpeg_path, settings.audio_chunk_seconds),
        asr,
        translation,
    )
    yield
    await app.state.registry.shutdown()
    if isinstance(translation, LibreTranslateEngine):
        await translation.close()


app = FastAPI(title="CHBP Subtitle Engine", version="1.0.0", lifespan=lifespan)
app.include_router(health.router, prefix="/api/v1")
app.include_router(channels.router, prefix="/api/v1")
app.include_router(subtitles.router, prefix="/api/v1")


@app.websocket("/ws/subtitles/{channel_id}")
async def subtitle_socket(socket: WebSocket, channel_id: str):
    hub = socket.app.state.hub
    await hub.subscribe(channel_id, socket)
    try:
        while True:
            await socket.receive_text()
    except WebSocketDisconnect:
        pass
    finally:
        hub.unsubscribe(channel_id, socket)
