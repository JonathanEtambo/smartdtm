# CHBP Smart Live TV

## Catalogue and home

Home and Direct consume the same cached, merged CHBP/IPTV-org catalogue. Search and combined filters operate locally, never per keystroke over the network. Home limits metadata cards to 6 featured, 8 Congolese and 8 international channels.

## Realtime

Shared PHP hosting does not guarantee persistent WebSocket processes. `realtime-gateway` is therefore a separate Node service. Configure Flutter with `--dart-define=ENABLE_REALTIME=true --dart-define=CHBP_REALTIME_URL=wss://...`. Local development may use `ws://`, but production must terminate TLS and validate Origin at the reverse proxy.

Presence is ephemeral and memory-backed. Reactions are memory-backed in this prototype and must be moved to an additive MySQL repository before production. Redis is required when scaling the gateway horizontally.

## Subtitles

Existing CHBP captions remain independent and video playback never depends on captions. Flutter's current `video_player` integration does not expose portable native HLS subtitle-track enumeration/selection, so native CC is not claimed as operational. The realtime protocol supports generated timestamped segments.

`SpeechToTextProvider`, `SubtitleTranslationProvider` and `SubtitlePipeline` establish one transcription per channel and cached FR/EN/RU translations. No provider or credential is configured. API keys must remain server-side. AI subtitles and translation are therefore prepared but unavailable until an ingest worker and real providers are deployed.
