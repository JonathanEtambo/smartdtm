# Déploiement cPanel

1. Créer la base MySQL, son utilisateur et attribuer tous les privilèges.
2. Importer `001_initial_schema.sql`, puis 002 à 008 et les seeders via phpMyAdmin.
3. Copier `backend` hors de `public_html` si possible. Faire pointer les document roots de `api` et `admin` vers `backend/public`.
4. Copier `.env.example` vers `.env` hors du dossier public et renseigner uniquement sur le serveur. Ne jamais le versionner.
5. Sélectionner PHP 8.1+, activer PDO MySQL, mbstring, fileinfo et OpenSSL. GD est facultatif.
6. Activer les certificats HTTPS puis `SESSION_SECURE=true`. Configurer précisément `CORS_ALLOWED_ORIGINS`.
7. Donner l’écriture uniquement au dossier d’uploads et à `storage/logs` (0750/0770 selon l’hébergeur). Interdire PHP dans les uploads.
8. Créer le premier administrateur avec `php backend/bin/create-admin.php` depuis Terminal cPanel, puis supprimer tout éventuel accès temporaire.
9. Vérifier `/api/v1/config`, `/api/v1/home`, `/api/v1/channels/1/live` et `/admin/login`.
10. Configurer l’URL HLS Cloudflare depuis le portail, jamais dans le code. Tester manuellement la playlist.

Le `.htaccess` route vers `index.php`, désactive l’indexation et ajoute les en-têtes de sécurité. Si les deux sous-domaines ont des document roots séparés, ils peuvent pointer vers le même front controller ; Apache distingue l’hôte.

## Validation complète

Créer une base de test et son utilisateur, accorder les privilèges, téléverser le backend, pointer le document root vers `backend/public`, créer `.env`, activer HTTPS et vérifier les permissions. Exécuter ensuite `diagnose.php`, `migrate.php`, `seed.php`, `create-admin.php`, désactiver/supprimer l’installateur, tester `/api/v1/health`, lancer le smoke test HTTP et ouvrir `/admin/login`.

La recette finale consiste à créer une chaîne, tester son flux, créer un programme, provoquer puis corriger un conflit, publier une rediffusion, publier une actualité, créer un éditeur et vérifier les résultats dans Flutter. Voir `ADMIN_ACCEPTANCE_TESTS.md`.

Si le Terminal cPanel est absent, activer temporairement `SETUP_ENABLED=true`, définir un `SETUP_TOKEN` aléatoire d’au moins 32 caractères, utiliser uniquement HTTPS avec l’en-tête ou paramètre `token`, puis remettre `SETUP_ENABLED=false` et supprimer `public/setup` après installation.
