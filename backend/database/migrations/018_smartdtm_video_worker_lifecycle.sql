-- SmartDTM only. Additive lifecycle timestamps for safe abandoned-job recovery.
-- Apply after 016 on an independently verified SmartDTM database.
ALTER TABLE replays
  ADD COLUMN encoding_queued_at DATETIME NULL,
  ADD COLUMN encoding_started_at DATETIME NULL,
  ADD COLUMN encoding_finished_at DATETIME NULL,
  ADD INDEX idx_smartdtm_vod_running (encoding_status, encoding_started_at);
