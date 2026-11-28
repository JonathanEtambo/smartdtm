-- Additive only. church_id uses the existing tenants identity.
CREATE TABLE youtube_channels (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 youtube_channel_id VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 church_id BIGINT UNSIGNED NULL,
 name VARCHAR(255) NOT NULL,
 url VARCHAR(2048) NOT NULL,
 logo_url VARCHAR(2048) NULL,
 description TEXT NULL,
 uploads_playlist_id VARCHAR(100) NOT NULL,
 is_active BOOLEAN NOT NULL DEFAULT TRUE,
 is_primary BOOLEAN NOT NULL DEFAULT FALSE,
 last_synced_at DATETIME NULL,
 last_discovered_at DATETIME NULL,
 uploads_cursor VARCHAR(512) NULL,
 last_error VARCHAR(100) NULL,
 created_at DATETIME NOT NULL,
 updated_at DATETIME NOT NULL,
 FOREIGN KEY (church_id) REFERENCES tenants(id),
 INDEX idx_youtube_church_active (church_id, is_active, is_primary)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE youtube_videos (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 youtube_video_id VARCHAR(11) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 channel_id BIGINT UNSIGNED NOT NULL,
 title VARCHAR(255) NOT NULL,
 description MEDIUMTEXT NULL,
 thumbnail_url VARCHAR(2048) NULL,
 published_at DATETIME NULL,
 broadcast_type ENUM('upcoming','live','completed','video','unavailable','unknown') NOT NULL DEFAULT 'unknown',
 duration INT UNSIGNED NOT NULL DEFAULT 0,
 is_embeddable BOOLEAN NOT NULL DEFAULT FALSE,
 scheduled_start_at DATETIME NULL,
 actual_start_at DATETIME NULL,
 actual_end_at DATETIME NULL,
 last_checked_at DATETIME NULL,
 updated_at DATETIME NOT NULL,
 FOREIGN KEY (channel_id) REFERENCES youtube_channels(id),
 INDEX idx_youtube_channel_publish (channel_id, published_at, id),
 INDEX idx_youtube_state_check (broadcast_type, last_checked_at),
 INDEX idx_youtube_publish (published_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE youtube_sync_logs (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 channel_id BIGINT UNSIGNED NULL,
 action VARCHAR(32) NOT NULL,
 started_at DATETIME NOT NULL,
 ended_at DATETIME NULL,
 videos_detected INT UNSIGNED NOT NULL DEFAULT 0,
 new_lives_detected INT UNSIGNED NOT NULL DEFAULT 0,
 quota_consumed_est INT UNSIGNED NOT NULL DEFAULT 0,
 errors VARCHAR(100) NULL,
 FOREIGN KEY (channel_id) REFERENCES youtube_channels(id),
 INDEX idx_youtube_logs_channel (channel_id, started_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
