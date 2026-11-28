import asyncio
import json

import httpx

from app.services.translation_service import LibreTranslateEngine


def test_libretranslate_populates_fr_en_ru_and_caches():
    calls = []

    def handler(request: httpx.Request):
        payload = json.loads(request.content)
        calls.append(payload)
        translated = {"en": "Good evening", "ru": "Добрый вечер"}[payload["target"]]
        return httpx.Response(200, json={"translatedText": translated})

    async def scenario():
        engine = LibreTranslateEngine(
            "http://translate.local", transport=httpx.MockTransport(handler)
        )
        first = await engine.translate("Bonsoir", "fr", ["fr", "en", "ru"])
        second = await engine.translate("Bonsoir", "fr", ["fr", "en", "ru"])
        await engine.close()
        return first, second

    first, second = asyncio.run(scenario())
    assert (
        first
        == second
        == {
            "fr": "Bonsoir",
            "en": "Good evening",
            "ru": "Добрый вечер",
        }
    )
    assert len(calls) == 2
