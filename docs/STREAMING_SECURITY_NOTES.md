# Sécurité streaming

Les secrets restent dans `.env`, `heartbeat.local.env` et le JSON Cloudflare ignorés par Git. L'endpoint heartbeat exige un Bearer token long, valide le slug, le statut, le suffixe `.m3u8` et une liste blanche d'hôtes. PDO utilise des requêtes préparées. L'administration conserve authentification, rôles et CSRF.

Limiter CORS aux origines réelles, forcer HTTPS en production, protéger les uploads par MIME/taille/noms générés et ne jamais écrire token ou mot de passe dans les logs. Les liens HLS sont publics pendant le test ; une évolution future pourra ajouter des URL signées. Aucun faux DRM n'est mis en œuvre.

Le cron cPanel recommandé, chaque minute : `php /chemin/backend/bin/expire-heartbeats.php`. Les journaux MediaMTX, tunnel et heartbeat sont séparés sous `streaming/logs`; les erreurs PHP suivent la politique d'hébergement.
