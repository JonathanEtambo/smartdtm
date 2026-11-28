-- Programmes d'église indépendants d'une chaîne de diffusion.
ALTER TABLE programs MODIFY channel_id BIGINT UNSIGNED NULL;
ALTER TABLE programs ADD venue VARCHAR(255) NULL;
ALTER TABLE programs ADD youtube_video_id VARCHAR(32) NULL;
