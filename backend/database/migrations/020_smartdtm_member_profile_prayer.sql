-- Apply after 019_smartdtm_member_media_auth.sql to the SmartDTM database only.
ALTER TABLE smartdtm_members ADD COLUMN display_name VARCHAR(120) NULL AFTER email;
ALTER TABLE prayer_requests ADD COLUMN member_id BIGINT UNSIGNED NULL AFTER tenant_id;
ALTER TABLE prayer_requests ADD INDEX idx_prayer_member (tenant_id, member_id, created_at);
ALTER TABLE prayer_requests ADD CONSTRAINT fk_prayer_smartdtm_member FOREIGN KEY (member_id) REFERENCES smartdtm_members(id) ON DELETE SET NULL;
