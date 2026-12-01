-- SmartDTM only. Apply after 013, 019 and 020 on its own database.
-- Existing announcements remain ordinary announcements.
ALTER TABLE smartdtm_members
  ADD COLUMN photo_url VARCHAR(255) NULL,
  ADD COLUMN thoughts_role ENUM('member','pastor','leader') NOT NULL DEFAULT 'member',
  ADD COLUMN thoughts_publish_enabled BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE announcements
  ADD COLUMN content_type ENUM('announcement','thought_day','thought_week') NOT NULL DEFAULT 'announcement',
  ADD COLUMN author_member_id BIGINT UNSIGNED NULL,
  ADD COLUMN scripture_reference VARCHAR(190) NULL,
  ADD COLUMN author_public_consent BOOLEAN NOT NULL DEFAULT FALSE,
  ADD CONSTRAINT fk_announcement_member_author FOREIGN KEY (author_member_id) REFERENCES smartdtm_members(id) ON DELETE SET NULL,
  ADD INDEX idx_thoughts_public (tenant_id,content_type,status,starts_at,ends_at),
  ADD INDEX idx_thoughts_author (tenant_id,author_member_id,created_at);
