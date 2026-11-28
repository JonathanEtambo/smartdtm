from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")
    app_env: str = "development"
    host: str = "0.0.0.0"
    port: int = 8000
    ffmpeg_path: str = "ffmpeg"
    asr_engine: str = "faster_whisper"
    whisper_model: str = "small"
    whisper_device: str = "cpu"
    whisper_compute_type: str = "int8"
    enable_translation: bool = False
    translation_url: str = "http://127.0.0.1:5000"
    translation_api_key: str = ""
    translation_timeout_seconds: float = 8.0
    mock_subtitles: bool = True
    mock_interval_seconds: float = 2.0
    audio_chunk_seconds: int = 5
    channel_idle_timeout_seconds: int = 60
    allowed_stream_hosts: str = "localhost,127.0.0.1"
    allow_public_hls_streams: bool = False

    @property
    def allowed_hosts(self) -> set[str]:
        return {
            x.strip().lower() for x in self.allowed_stream_hosts.split(",") if x.strip()
        }


@lru_cache
def get_settings() -> Settings:
    return Settings()
