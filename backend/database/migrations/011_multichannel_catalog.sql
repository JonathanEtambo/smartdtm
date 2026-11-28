ALTER TABLE channels
  ADD country_code CHAR(2) NULL AFTER description,
  ADD language VARCHAR(10) NULL AFTER country_code,
  ADD category_id BIGINT UNSIGNED NULL AFTER language,
  ADD source_type ENUM('owned','partner','external_public') NOT NULL DEFAULT 'owned' AFTER stream_type,
  ADD source_name VARCHAR(150) NULL AFTER source_type,
  ADD source_url VARCHAR(2048) NULL AFTER source_name,
  ADD external_id VARCHAR(190) NULL AFTER source_url,
  ADD rights_status ENUM('owned','authorized','verified_public','pending_review','blocked') NOT NULL DEFAULT 'owned' AFTER external_id,
  ADD availability_status ENUM('online','offline','unknown') NOT NULL DEFAULT 'unknown' AFTER stream_status,
  ADD is_featured TINYINT(1) NOT NULL DEFAULT 0 AFTER is_visible,
  ADD last_checked_at DATETIME NULL AFTER last_stream_check_at,
  ADD last_online_at DATETIME NULL AFTER last_checked_at,
  ADD CONSTRAINT fk_channels_category FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL,
  ADD UNIQUE INDEX uq_channels_external_source (tenant_id,source_name,external_id),
  ADD INDEX idx_channels_catalog (tenant_id,rights_status,is_visible,status,country_code,category_id,source_type,is_featured);
UPDATE channels SET source_type='owned',rights_status='owned',language=COALESCE(language,default_language),availability_status=CASE stream_status WHEN 'live' THEN 'online' WHEN 'offline' THEN 'offline' ELSE 'unknown' END,last_checked_at=COALESCE(last_checked_at,last_stream_check_at),last_online_at=CASE WHEN stream_status='live' THEN COALESCE(last_online_at,last_stream_check_at,last_heartbeat_at) ELSE last_online_at END;
