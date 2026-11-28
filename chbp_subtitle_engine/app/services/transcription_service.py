from abc import ABC, abstractmethod
from dataclasses import dataclass
import asyncio


@dataclass(frozen=True)
class Transcript:
    text: str
    language: str


class TranscriptionEngine(ABC):
    @abstractmethod
    async def transcribe(self, pcm: bytes, language: str) -> Transcript | None: ...


class FasterWhisperTranscriptionEngine(TranscriptionEngine):
    def __init__(self, model_name: str, device: str, compute_type: str):
        self._args = (model_name, device, compute_type)
        self._model = None
        self._lock = asyncio.Lock()

    async def _load(self):
        async with self._lock:
            if self._model is None:
                from faster_whisper import WhisperModel

                name, device, compute = self._args
                self._model = await asyncio.to_thread(
                    WhisperModel, name, device=device, compute_type=compute
                )
        return self._model

    async def transcribe(self, pcm: bytes, language: str) -> Transcript | None:
        import io
        import wave

        model = await self._load()
        data = io.BytesIO()
        with wave.open(data, "wb") as wav:
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(16000)
            wav.writeframes(pcm)
        # BytesIO remains positioned at EOF after writing. PyAV/Faster-Whisper
        # expects a readable media stream starting at its header.
        data.seek(0)
        segments, info = await asyncio.to_thread(
            model.transcribe, data, language=None if language == "auto" else language
        )
        text = " ".join(x.text.strip() for x in segments).strip()
        return Transcript(text, info.language or language) if text else None
