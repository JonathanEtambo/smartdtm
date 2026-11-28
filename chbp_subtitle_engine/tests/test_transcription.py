import asyncio

from app.services.transcription_service import FasterWhisperTranscriptionEngine


class _Info:
    language = "fr"


class _Segment:
    text = " bonjour "


class _FakeModel:
    def transcribe(self, audio, language=None):
        assert audio.tell() == 0
        assert audio.read(4) == b"RIFF"
        return [_Segment()], _Info()


def test_wav_buffer_is_rewound_before_transcription():
    engine = FasterWhisperTranscriptionEngine("tiny", "cpu", "int8")
    engine._model = _FakeModel()
    result = asyncio.run(engine.transcribe(b"\x00\x00" * 160, "auto"))
    assert result is not None
    assert result.text == "bonjour"
    assert result.language == "fr"
