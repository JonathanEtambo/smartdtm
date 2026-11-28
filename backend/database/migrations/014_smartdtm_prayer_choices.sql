-- Apply only to the dedicated SmartDTM database after 013_client_features.sql.
-- Additive: preserve every existing prayer request.
ALTER TABLE prayer_requests
  ADD COLUMN details TEXT NULL,
  ADD COLUMN confidential_requested BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN recontact_requested BOOLEAN NOT NULL DEFAULT FALSE;
