import asyncio
from collections import defaultdict
from fastapi import WebSocket
from ..models.subtitle import SubtitleSegment


class SubtitleHub:
    def __init__(self):
        self._clients: dict[str, set[WebSocket]] = defaultdict(set)

    @property
    def client_count(self):
        return sum(map(len, self._clients.values()))

    async def subscribe(self, channel_id: str, socket: WebSocket):
        await socket.accept()
        self._clients[channel_id].add(socket)

    def unsubscribe(self, channel_id: str, socket: WebSocket):
        self._clients[channel_id].discard(socket)

    async def broadcast(self, segment: SubtitleSegment):
        payload = segment.model_dump(mode="json")
        sockets = list(self._clients[segment.channel_id])
        results = await asyncio.gather(
            *(s.send_json(payload) for s in sockets), return_exceptions=True
        )
        for socket, result in zip(sockets, results):
            if isinstance(result, Exception):
                self.unsubscribe(segment.channel_id, socket)
