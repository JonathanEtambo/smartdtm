-- Additive tenant-scoped client features. No payment is enabled by this migration.
CREATE TABLE announcements (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 tenant_id BIGINT UNSIGNED NOT NULL,
 title VARCHAR(190) NOT NULL,
 description TEXT NOT NULL,
 category VARCHAR(80) NOT NULL DEFAULT 'Information',
 image_url VARCHAR(2048) NULL,
 action_url VARCHAR(2048) NULL,
 starts_at DATETIME NOT NULL,
 ends_at DATETIME NULL,
 display_order INT NOT NULL DEFAULT 0,
 status ENUM('draft','published','disabled') NOT NULL DEFAULT 'draft',
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
 INDEX idx_announcement_public (tenant_id,status,starts_at,ends_at,display_order)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE video_playlists (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 tenant_id BIGINT UNSIGNED NOT NULL,
 title VARCHAR(190) NOT NULL,
 description TEXT NULL,
 status ENUM('draft','published','disabled') NOT NULL DEFAULT 'draft',
 display_order INT NOT NULL DEFAULT 0,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
 INDEX idx_playlist_public (tenant_id,status,display_order)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE video_playlist_items (
 playlist_id BIGINT UNSIGNED NOT NULL,
 video_id BIGINT UNSIGNED NOT NULL,
 display_order INT NOT NULL DEFAULT 0,
 PRIMARY KEY (playlist_id,video_id),
 FOREIGN KEY (playlist_id) REFERENCES video_playlists(id) ON DELETE CASCADE,
 FOREIGN KEY (video_id) REFERENCES youtube_videos(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE church_contacts (
 tenant_id BIGINT UNSIGNED PRIMARY KEY,
 address TEXT NULL,
 email VARCHAR(255) NULL,
 phone VARCHAR(40) NULL,
 hours VARCHAR(255) NULL,
 website VARCHAR(2048) NULL,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE prayer_requests (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 tenant_id BIGINT UNSIGNED NOT NULL,
 name VARCHAR(120) NULL,
 phone VARCHAR(40) NULL,
 email VARCHAR(255) NULL,
 category VARCHAR(80) NULL,
 message TEXT NOT NULL,
 anonymous BOOLEAN NOT NULL DEFAULT FALSE,
 status ENUM('new','received','in_prayer','closed') NOT NULL DEFAULT 'new',
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
 INDEX idx_prayer_private (tenant_id,status,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE donation_methods (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 tenant_id BIGINT UNSIGNED NOT NULL,
 label VARCHAR(120) NOT NULL,
 instructions TEXT NOT NULL,
 currency CHAR(3) NOT NULL,
 is_verified BOOLEAN NOT NULL DEFAULT FALSE,
 is_active BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
 INDEX idx_donation_methods_public (tenant_id,is_verified,is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE donation_transactions (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 tenant_id BIGINT UNSIGNED NOT NULL,
 reference CHAR(36) NOT NULL UNIQUE,
 type ENUM('don','offrande') NOT NULL,
 amount DECIMAL(14,2) NOT NULL,
 currency CHAR(3) NOT NULL,
 status ENUM('pending','processing','paid','failed','cancelled') NOT NULL DEFAULT 'pending',
 provider VARCHAR(80) NULL,
 provider_reference VARCHAR(190) NULL,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
 INDEX idx_donation_private (tenant_id,status,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
