-- SmartDTM only. Apply after 014 to an independently identified SmartDTM database.
-- Existing replay rows remain unverified and are excluded until an authorized
-- administrator checks the original file and marks media_verified_at.
ALTER TABLE replays
  ADD COLUMN media_verified_at DATETIME NULL,
  ADD COLUMN rights_confirmed_at DATETIME NULL,
  ADD COLUMN download_allowed BOOLEAN NOT NULL DEFAULT FALSE,
  ADD INDEX idx_smartdtm_vod_catalog (tenant_id, status, media_verified_at, published_at, id);

CREATE TABLE smartdtm_vod_playlists (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  tenant_id BIGINT UNSIGNED NOT NULL,
  title VARCHAR(190) NOT NULL,
  description TEXT NULL,
  thumbnail VARCHAR(2048) NULL,
  status ENUM('draft','published','disabled') NOT NULL DEFAULT 'draft',
  display_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_smartdtm_vod_playlist_tenant (id, tenant_id),
  INDEX idx_smartdtm_vod_playlist_public (tenant_id, status, display_order, id),
  FOREIGN KEY (tenant_id) REFERENCES tenants(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE smartdtm_vod_playlist_items (
  playlist_id BIGINT UNSIGNED NOT NULL,
  tenant_id BIGINT UNSIGNED NOT NULL,
  replay_id BIGINT UNSIGNED NOT NULL,
  display_order INT NOT NULL DEFAULT 0,
  PRIMARY KEY (playlist_id, replay_id),
  INDEX idx_smartdtm_vod_playlist_order (playlist_id, display_order, replay_id),
  FOREIGN KEY (playlist_id, tenant_id)
    REFERENCES smartdtm_vod_playlists(id, tenant_id) ON DELETE CASCADE,
  FOREIGN KEY (replay_id) REFERENCES replays(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
