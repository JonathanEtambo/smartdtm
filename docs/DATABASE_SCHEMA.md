# Schéma MySQL CHBP

`001_initial_schema.sql` est conservée. Les migrations incrémentales 002–008 ajoutent authentification, rôles, sessions, planification, workflow des rediffusions, actualités, branding, paramètres de flux, audit et index.

Tables finales principales : `tenants`, `channels`, leurs traductions, `categories`, `programs`, `replays`, `news`, traductions FR/EN/RU, `presenters`, sources et pistes média, tags, `users`, `roles`, `permissions`, `role_permissions`, `admin_sessions`, `tenant_settings`, `audit_logs`, favoris et progression.

Les slugs métier sont uniques par tenant, les traductions par contenu/langue, et les utilisateurs par e-mail. Toutes les données métier sont filtrées par `tenant_id`. Encodage : `utf8mb4`, collation `utf8mb4_unicode_ci` compatible MySQL/MariaDB.

Ordre d’installation : importer `001`, puis chaque migration 002–008 dans l’ordre, enfin les seeders. Toujours sauvegarder avant migration.
