# Audit de la plateforme CHBP déployée — 3 août 2026

## A. Résumé

État général : **PARTIAL**. Le socle HTTPS, l’authentification, l’API des chaînes et la protection des fichiers sensibles répondent. La production déployée retourne toutefois HTTP 500 pour les programmes, rediffusions et l’accueil API, ce qui indique un schéma Hostinger non aligné avec les migrations attendues. Le direct réel n’est pas validé : la chaîne est hors ligne et aucun manifeste HLS actif n’a été observé.

La version locale corrigée ajoute les pages publiques, les endpoints mobiles manquants, la protection SSRF, une limitation du heartbeat, l’expiration de session, des erreurs 403 propres et un tableau de bord alimenté par MySQL.

La plateforme n’est **pas encore prête pour le test mobile de bout en bout** tant que les migrations Hostinger, l’authentification distante, un programme, une rediffusion et un flux HLS réel ne sont pas validés.

## B. Résultats de l’audit

| Module | État | Résultat réel |
|---|---|---|
| Site public | PARTIAL | Déploiement actuel redirige `/` vers l’administration. Page publique ajoutée localement, non encore redéployée. |
| Authentification | PARTIAL | Login HTTPS chargé, CSRF/session/lockout présents dans le code. Connexion valide, déconnexion et rôles non testés en production faute de compte confirmé. |
| Chaînes | PARTIAL | Liste et détail API répondent. CRUD distant non testé. Page publique et sécurité heartbeat ajoutées localement. |
| Programmes | FAIL production / PASS local | `/api/v1/programs` retourne 500 en production. Requête et conflit validés sur la base locale migrée. |
| Calendrier | NOT TESTED | Aucune vue calendrier professionnelle complète dans le code actuel. |
| Direct | PARTIAL | Prévisualisation présente ; manifeste réel non disponible. |
| Heartbeat | PARTIAL | Dernier heartbeat stocké ; authentification testée localement. Limitation et isolation tenant ajoutées, non redéployées. |
| Rediffusions | FAIL production / PASS local | `/api/v1/replays` retourne 500 en production. Création/API validées transactionnellement en local. |
| API | PARTIAL | Health et chaînes répondent ; programmes/home/replays échouent en production. Endpoints spécialisés ajoutés localement. |
| Responsive | PASS local ciblé | 320, 375, 390, 768, 1024, 1366 et 1920 px sans débordement horizontal sur accueil public et login. |
| UX/UI | PARTIAL | Base cohérente et responsive ; formulaires et calendrier restent à approfondir. |
| Sécurité | PARTIAL | CSRF, PDO, session régénérée, fichiers sensibles bloqués. Secrets codés en dur retirés. SSRF et heartbeat renforcés localement. |
| Performance | PARTIAL | Réponses externes observées autour de 1,2–1,4 s ; première redirection HTTP à 8,5 s. Pas de test de charge. |

## Disponibilité externe

| Vérification | Résultat | Détail | Correction |
|---|---|---|---|
| DNS | PASS | Domaine résolu vers l’infrastructure Hostinger. | Aucune. |
| HTTPS/TLS | PASS | TLS 1.3, certificat CN `live.fermekilo6.com`, Let’s Encrypt, valide du 03/08/2026 au 01/11/2026. | Surveiller le renouvellement automatique. |
| HTTP → HTTPS | PASS | HTTP 301 vers HTTPS, aucune boucle observée. | Aucune. |
| Login | PASS lecture | HTTP 200. | Tester avec un compte autorisé. |
| CSS/JS | PASS | `/assets/admin.css` et `/assets/admin.js` HTTP 200. | Ajouter versionnement/cache lors d’une phase performance. |
| API health | PASS | HTTP 200, base connectée. | Étendre l’audit de schéma via CLI. |
| API chaînes | PASS | Une chaîne visible, statut hors ligne. | Ajouter logo et données réelles. |
| API programmes | FAIL | HTTP 500. | Exécuter migrations et `schema-audit.php` sur Hostinger. |
| API rediffusions | FAIL | HTTP 500. | Exécuter migrations et `schema-audit.php` sur Hostinger. |
| Fichiers sensibles | PASS | `.env`, config, migrations et logs renvoient 403. | Maintenir les règles Apache. |

## C. Fichiers modifiés pendant l’audit

- `backend/public/index.php` : routes publiques/mobile, 403 CSRF, 404 publique et heartbeat limité.
- `backend/app/Services/ChannelStreamingService.php` : isolation tenant et endpoints programmes/rediffusions.
- `backend/app/Services/StreamCheckService.php` : protection SSRF, HTTPS, contrôle HTTP/HLS et refus des redirections.
- `backend/app/Repositories/AdminRepository.php` : archivage par module et statistiques réelles.
- `backend/app/Middleware/Permission.php` : réponse 403 propre.
- `backend/app/Services/AuthService.php`, `backend/bootstrap/app.php`, `backend/config/config.php` : expiration de session et suppression des secrets codés en dur.
- `backend/app/Support/RateLimiter.php` : limite fichier compatible cPanel.
- `backend/app/Views/public/channels/*`, `backend/public/assets/public.css`, `public-player.js` : pages publiques responsive.
- `backend/app/Views/admin/dashboard.php`, `layouts/header.php`, `errors/403.php` : données réelles, menus autorisés et erreurs propres.
- `backend/bin/schema-audit.php` : diagnostic de schéma Hostinger.
- `backend/tests/run.php`, `backend/tests/integration.php` : sécurité SSRF et tests transactionnels.

## D. Migrations

Aucune nouvelle migration n’a été nécessaire pendant cet audit. La migration la plus récente reste `009_streaming_test_channels.sql`.

Commandes obligatoires sur Hostinger :

```bash
php bin/migration-status.php
php bin/migrate.php
php bin/schema-audit.php
```

Résultat local de `schema-audit.php` : toutes les tables/colonnes/requêtes requises sont compatibles. Résultat Hostinger : **NOT TESTED**, commande à exécuter après téléversement.

## E. Tests exécutés

- `php backend/bin/lint.php` : 50 fichiers PHP valides, 0 erreur.
- `php backend/tests/run.php` : 13 tests, 0 échec.
- `php backend/tests/integration.php` : 7 intégrations transactionnelles, 0 échec, rollback final.
- `flutter test test/local_streaming_test.dart test/settings_and_ui_test.dart` : 16 tests, 0 échec.
- Smoke HTTP local : 11 routes contrôlées, réponses attendues 200/404.
- Responsive navigateur : 7 largeurs × 2 pages, aucun débordement horizontal.
- Console page publique locale : aucune erreur ou alerte JavaScript observée lorsque la chaîne est hors ligne.

Non exécutés : Firefox/Edge réels, connexion admin production, mutations de production, upload réel, calendrier, HLS actif, arrêt/reprise OBS et charge multi-appareils.

## F. URLs réellement testées

- `https://live.fermekilo6.com/`
- `/admin/login`, `/assets/admin.css`, `/assets/admin.js`
- `/api/v1/health`, `/api/v1/config`, `/api/v1/channels`, `/api/v1/channels/chbp-tv`
- `/api/v1/programs`, `/api/v1/replays`, `/api/v1/home`
- `/api/v1/channels/chbp-tv/programs`, `/channels/chbp-tv`
- `/.env`, `/config/config.php`, `/database/migrations/001_initial_schema.sql`, `/storage/logs/app.log`, `/setup`

## G. Identifiants

Aucun mot de passe n’est consigné dans ce rapport. Le mot de passe MySQL précédemment exposé doit être renouvelé. Un compte administrateur de recette doit être créé/configuré directement sur Hostinger avant les tests CRUD distants.

## H. Limitations et suites

- Le direct dépend de MediaMTX local, OBS/FFmpeg et du tunnel Cloudflare ; aucun flux actif n’a été validé.
- `live.fermekilo6.com` héberge actuellement le backend Hostinger alors qu’il était aussi prévu pour le tunnel vidéo. Séparer idéalement `api.fermekilo6.com` et `live.fermekilo6.com`.
- Le calendrier complet, la transition programme→rediffusion, les uploads intégrés aux formulaires et certaines pages paramètres/audit restent incomplets.
- L’hébergement mutualisé impose cron PHP et cache fichier ; aucun daemon, Redis ou accès root n’est requis par les corrections.
- Avant production massive : séparer API/streaming, utiliser un CDN/plateforme vidéo, réaliser un test HLS réel puis des mesures à 3, 5 et 10 appareils.
