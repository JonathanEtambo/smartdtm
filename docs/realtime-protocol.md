# CHBP Realtime Protocol v1

Production uses `wss://` through `CHBP_REALTIME_URL`. One multiplexed connection carries presence, reactions and generated subtitles. Every client message includes `protocol_version: 1`.

Client events: `join_channel`, `leave_channel`, `heartbeat`, `reaction`, `subtitle_subscribe`, `subtitle_unsubscribe`.

Server events: `viewer_count`, `reaction_update`, `subtitle_segment`, `error`, `pong`.

Presence uses a playback-session UUID and a 15-second client heartbeat. Sessions expire after 45 seconds. Counts represent active viewers inside CHBP Connect only. The prototype store is memory-only; multi-instance deployment requires a Redis-backed implementation.

Reactions target either `program:<id>` or `live_channel:<stable-channel-id>`. A session owns at most one reaction per target. The memory implementation is suitable for local validation only; production persistence must use the CHBP database.

Subtitle publishing is reserved for a worker authenticated with `CHBP_SUBTITLE_WORKER_TOKEN`. Payloads contain `channel_id`, `sequence`, `language`, `start_ms`, `end_ms`, `text`, `source`, and latency timestamps. No STT or translation provider is configured by this repository.
