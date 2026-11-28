ALTER TABLE channels
  ADD name VARCHAR(150) NULL AFTER slug,
  ADD description TEXT NULL AFTER name,
  ADD stream_url VARCHAR(2048) NULL AFTER production_hls_url,
  ADD stream_type ENUM('hls','webrtc','dash') NOT NULL DEFAULT 'hls' AFTER stream_url,
  ADD is_visible TINYINT(1) NOT NULL DEFAULT 1 AFTER stream_type,
  ADD last_heartbeat_at DATETIME NULL AFTER last_stream_check_at,
  ADD last_stream_error VARCHAR(500) NULL AFTER last_heartbeat_at,
  ADD INDEX idx_channels_public (tenant_id,is_visible,status,display_order),
  ADD INDEX idx_channels_heartbeat (stream_status,last_heartbeat_at);

UPDATE channels c
LEFT JOIN channel_translations t ON t.channel_id=c.id AND t.language_code='fr'
SET c.name=COALESCE(c.name,t.name,c.short_name,c.slug),
    c.description=COALESCE(c.description,t.description),
    c.stream_url=COALESCE(c.stream_url,c.production_hls_url,c.local_hls_url);
