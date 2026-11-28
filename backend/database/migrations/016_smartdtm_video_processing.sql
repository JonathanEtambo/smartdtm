-- SmartDTM only; requires 015. Run on an independently identified test DB first.
-- Originals live outside public/ and are retained until an explicit retention policy is approved.
ALTER TABLE replays
  ADD COLUMN original_storage_key VARCHAR(255) NULL,
  ADD COLUMN original_format VARCHAR(12) NULL,
  ADD COLUMN original_file_bytes BIGINT UNSIGNED NULL,
  ADD COLUMN requested_status ENUM('draft','scheduled','published','unpublished') NULL,
  ADD COLUMN encoding_status ENUM('pending','running','ready','failed') NOT NULL DEFAULT 'ready',
  ADD COLUMN encoding_error VARCHAR(500) NULL,
  ADD COLUMN output_file_bytes BIGINT UNSIGNED NULL,
  ADD COLUMN output_sha256 CHAR(64) NULL,
  ADD COLUMN media_version CHAR(32) NULL,
  ADD COLUMN encoded_at DATETIME NULL,
  ADD INDEX idx_smartdtm_vod_encoding (encoding_status, id);
