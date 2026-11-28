ALTER TABLE categories ADD color CHAR(7) NULL,ADD display_order INT NOT NULL DEFAULT 0,ADD status ENUM('active','inactive') NOT NULL DEFAULT 'active',ADD INDEX idx_categories_tenant_order(tenant_id,status,display_order);
ALTER TABLE channel_translations ADD INDEX idx_channel_translation_language(language_code);
ALTER TABLE category_translations ADD INDEX idx_category_translation_language(language_code);
ALTER TABLE program_translations ADD INDEX idx_program_translation_language(language_code);
ALTER TABLE replay_translations ADD INDEX idx_replay_translation_language(language_code);
