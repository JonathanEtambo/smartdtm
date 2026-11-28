import shutil
from fastapi import APIRouter, Request

router = APIRouter()


@router.get("/health")
async def health(request: Request):
    registry = request.app.state.registry
    ffmpeg = shutil.which(request.app.state.settings.ffmpeg_path) is not None
    return {
        "status": "ok"
        if ffmpeg or request.app.state.settings.mock_subtitles
        else "degraded",
        "ffmpeg": ffmpeg,
        "asr": request.app.state.settings.mock_subtitles
        or registry.transcription is not None,
        "active_channels": len(registry.workers),
        "websocket_clients": request.app.state.hub.client_count,
        "mock": request.app.state.settings.mock_subtitles,
    }
