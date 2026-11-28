from datetime import datetime, timezone
from pydantic import BaseModel, Field, field_validator


class StartRequest(BaseModel):
    channel_id: str = Field(min_length=1, max_length=128, pattern=r"^[A-Za-z0-9_.:-]+$")
    stream_url: str | None = None
    source_language: str = "auto"
    target_languages: list[str] = Field(default_factory=lambda: ["fr", "en", "ru"])

    @field_validator("source_language")
    @classmethod
    def source_supported(cls, value: str) -> str:
        if value not in {"auto", "fr", "en", "ru"}:
            raise ValueError("unsupported source language")
        return value

    @field_validator("target_languages")
    @classmethod
    def targets_supported(cls, value: list[str]) -> list[str]:
        if not value or any(x not in {"fr", "en", "ru"} for x in value):
            raise ValueError("target languages must contain fr, en or ru")
        return list(dict.fromkeys(value))


class StopRequest(BaseModel):
    channel_id: str


class SubtitleSegment(BaseModel):
    type: str = "subtitle"
    channel_id: str
    sequence: int
    source_language: str | None = None
    start_ms: int
    end_ms: int
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    texts: dict[str, str | None]
