from abc import ABC, abstractmethod
import asyncio
import logging
from collections import OrderedDict

import httpx

log = logging.getLogger("chbp.subtitle.translation")


class TranslationEngine(ABC):
    @abstractmethod
    async def translate(
        self, text: str, source: str, targets: list[str]
    ) -> dict[str, str | None]: ...


class NoOpTranslationEngine(TranslationEngine):
    async def translate(
        self, text: str, source: str, targets: list[str]
    ) -> dict[str, str | None]:
        result = {target: None for target in targets}
        if source in result:
            result[source] = text
        elif source == "auto" and targets:
            result[targets[0]] = text
        return result


class LibreTranslateEngine(TranslationEngine):
    """Async LibreTranslate client with bounded cache and per-target fallback."""

    def __init__(
        self,
        base_url: str,
        *,
        api_key: str = "",
        timeout_seconds: float = 8.0,
        cache_size: int = 1000,
        transport: httpx.AsyncBaseTransport | None = None,
    ):
        self._client = httpx.AsyncClient(
            base_url=base_url.rstrip("/"),
            timeout=timeout_seconds,
            transport=transport,
        )
        self._api_key = api_key
        self._cache_size = cache_size
        self._cache: OrderedDict[tuple[str, str, str], str] = OrderedDict()

    async def translate(
        self, text: str, source: str, targets: list[str]
    ) -> dict[str, str | None]:
        result: dict[str, str | None] = {target: None for target in targets}
        if source in result:
            result[source] = text
        jobs = [
            self._translate_one(text, source, target)
            for target in targets
            if target != source
        ]
        translated = await asyncio.gather(*jobs, return_exceptions=True)
        translated_targets = [target for target in targets if target != source]
        for target, value in zip(translated_targets, translated):
            if isinstance(value, Exception):
                log.warning(
                    "[SUBTITLE] translation unavailable source=%s target=%s error=%s",
                    source,
                    target,
                    value,
                )
            else:
                result[target] = value
        return result

    async def _translate_one(self, text: str, source: str, target: str) -> str:
        key = (text, source, target)
        cached = self._cache.get(key)
        if cached is not None:
            self._cache.move_to_end(key)
            return cached
        payload = {
            "q": text,
            "source": source if source in {"fr", "en", "ru"} else "auto",
            "target": target,
            "format": "text",
        }
        if self._api_key:
            payload["api_key"] = self._api_key
        response = await self._client.post("/translate", json=payload)
        response.raise_for_status()
        translated = response.json().get("translatedText", "").strip()
        if not translated:
            raise ValueError("empty translation")
        self._cache[key] = translated
        self._cache.move_to_end(key)
        while len(self._cache) > self._cache_size:
            self._cache.popitem(last=False)
        return translated

    async def close(self):
        await self._client.aclose()
