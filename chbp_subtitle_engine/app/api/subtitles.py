from fastapi import APIRouter, HTTPException, Request
from ..models.subtitle import StartRequest, StopRequest

router = APIRouter()


@router.post("/subtitles/start")
async def start(body: StartRequest, request: Request):
    try:
        state, created = await request.app.state.registry.start(body)
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    return {
        "success": True,
        "channel_id": body.channel_id,
        "status": state.status if not created else "starting",
        "already_running": not created,
    }


@router.post("/subtitles/stop")
async def stop(body: StopRequest, request: Request):
    stopped = await request.app.state.registry.stop(body.channel_id)
    if not stopped:
        raise HTTPException(404, "channel worker not found")
    return {"success": True, "channel_id": body.channel_id, "status": "stopped"}


@router.get("/subtitles/status/{channel_id}")
async def status(channel_id: str, request: Request):
    state = request.app.state.registry.workers.get(channel_id)
    if not state:
        raise HTTPException(404, "channel worker not found")
    return {
        "channel_id": channel_id,
        "status": state.status,
        "sequence": state.sequence,
        "error": state.error,
    }
