CREATE TABLE IF NOT EXISTS live_caption_sessions (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, tenant_id BIGINT UNSIGNED NOT NULL, channel_id BIGINT UNSIGNED NOT NULL, program_id BIGINT UNSIGNED NULL,
 status ENUM('draft','active','completed','cancelled') NOT NULL DEFAULT 'draft', started_at DATETIME NULL, ended_at DATETIME NULL,
 created_by BIGINT UNSIGNED NOT NULL, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 INDEX idx_caption_session_channel(tenant_id,channel_id,status), FOREIGN KEY(channel_id) REFERENCES channels(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE IF NOT EXISTS live_caption_cues (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, tenant_id BIGINT UNSIGNED NOT NULL, session_id BIGINT UNSIGNED NOT NULL, language_code CHAR(2) NOT NULL,
 cue_text TEXT NOT NULL, starts_at DATETIME NOT NULL, ends_at DATETIME NOT NULL, is_active TINYINT(1) NOT NULL DEFAULT 1,
 created_by BIGINT UNSIGNED NOT NULL, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 INDEX idx_caption_active(tenant_id,session_id,language_code,starts_at,ends_at,is_active), FOREIGN KEY(session_id) REFERENCES live_caption_sessions(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE IF NOT EXISTS live_viewer_sessions (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, tenant_id BIGINT UNSIGNED NOT NULL, channel_id BIGINT UNSIGNED NOT NULL,
 session_uuid CHAR(36) NOT NULL, session_token_hash CHAR(64) NOT NULL, platform VARCHAR(30) NULL, app_version VARCHAR(30) NULL,
 playback_state ENUM('playing','buffering','paused','background','stopped','error') NOT NULL DEFAULT 'playing', subtitle_language CHAR(2) NULL,
 started_at DATETIME NOT NULL, last_seen_at DATETIME NOT NULL, ended_at DATETIME NULL, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 UNIQUE KEY uq_live_viewer_uuid(tenant_id,session_uuid), UNIQUE KEY uq_live_viewer_token(session_token_hash),
 INDEX idx_live_viewer_active(tenant_id,channel_id,last_seen_at,ended_at), FOREIGN KEY(channel_id) REFERENCES channels(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE IF NOT EXISTS live_viewer_daily_stats (
 tenant_id BIGINT UNSIGNED NOT NULL, channel_id BIGINT UNSIGNED NOT NULL, stat_date DATE NOT NULL, peak_viewers INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(tenant_id,channel_id,stat_date), FOREIGN KEY(channel_id) REFERENCES channels(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
