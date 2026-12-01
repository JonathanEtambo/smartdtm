-- SmartDTM only. Apply after migration 021 on the SmartDTM database.
-- Counts represent playback starts inside SmartDTM, not YouTube's global view count.
ALTER TABLE replays ADD COLUMN view_count BIGINT UNSIGNED NOT NULL DEFAULT 0;
ALTER TABLE youtube_videos ADD COLUMN smartdtm_view_count BIGINT UNSIGNED NOT NULL DEFAULT 0;

CREATE TABLE smartdtm_media_view_events (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  tenant_id BIGINT UNSIGNED NOT NULL,
  media_kind ENUM('replay','live') NOT NULL,
  media_id BIGINT UNSIGNED NOT NULL,
  event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  viewed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_smartdtm_media_view_event (tenant_id,media_kind,media_id,event_id),
  INDEX idx_smartdtm_media_view_recent (tenant_id,media_kind,media_id,viewed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
