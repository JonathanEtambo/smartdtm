-- Manual rollback for staging only. Back up data first; this removes client feature records.
DROP TABLE IF EXISTS donation_transactions;
DROP TABLE IF EXISTS donation_methods;
DROP TABLE IF EXISTS prayer_requests;
DROP TABLE IF EXISTS church_contacts;
DROP TABLE IF EXISTS video_playlist_items;
DROP TABLE IF EXISTS video_playlists;
DROP TABLE IF EXISTS announcements;
DELETE FROM schema_migrations WHERE migration='migration:013_client_features.sql';
