from fastapi import APIRouter, Request

router = APIRouter()


@router.get("/channels")
async def channels(request: Request):
    return [
        {"channel_id": key, "status": value.status, "sequence": value.sequence}
        for key, value in request.app.state.registry.workers.items()
    ]
