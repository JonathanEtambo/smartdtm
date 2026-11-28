# CHBP — Sous-titres et compteur du direct

## Verdict

**SOUS-TITRES ET COMPTEUR LIVE CHBP : PARTIAL**

L’implémentation locale, l’analyse Flutter, les tests existants et la compilation APK réussissent. Le déploiement Hostinger, la migration de production, les essais FR/EN/RU sur Android et le compteur avec au moins deux appareils restent obligatoires avant un verdict PASS.

## État préservé

- Branche de travail : `codex/live-subtitles-viewers`
- Commit stable préservé : `a969f56`
- Tag préservé : `chbp-live-stable-before-advanced-player`
- Aucun changement OBS, MediaMTX, Cloudflare, URL HLS ou ABR.

## Architecture des sous-titres

- Mode live manuel : session opérateur par chaîne, cues séparés FR/EN/RU et durée explicite.
- Console : `/admin/live-captions`.
- API langues : `GET /api/v1/channels/{slug}/captions`.
- API cue actif : `GET /api/v1/channels/{slug}/captions/{fr|en|ru}`.
- Flutter interroge uniquement la langue choisie toutes les trois secondes lorsque le lecteur est actif.
- Overlay lisible en portrait et plein écran ; aucune traduction automatique simulée.
- Synchronisation : dates serveur `starts_at`/`ends_at`, avec une latence attendue de quelques secondes due au polling.
- Le service d’upload WebVTT valide extension, MIME, taille et en-tête `WEBVTT`; son formulaire complet par rediffusion reste à finaliser et tester.

## Architecture du compteur

- Sessions anonymes UUID ; aucune donnée personnelle collectée.
- Token aléatoire temporaire ; seul son SHA-256 est stocké.
- `POST /api/v1/live-viewers/join`
- `POST /api/v1/live-viewers/heartbeat`
- `POST /api/v1/live-viewers/leave`
- `GET /api/v1/channels/{slug}/live-viewers`
- Heartbeat : 30 secondes.
- TTL : 90 secondes.
- États actifs : `playing`, `buffering`.
- Rotation et plein écran réutilisent le même lecteur et la même session.
- Passage en arrière-plan : état `background`, polling suspendu.
- Cron Hostinger : `php /CHEMIN/backend/bin/cleanup-live-viewers.php` toutes les minutes.

## Administration

- Menu « Sous-titres du direct ».
- Création et fin de session, saisie indépendante FR/EN/RU, durée d’affichage et historique récent.
- Tableau de bord : actifs maintenant, pic du jour, sessions du jour.
- Actions opérateur journalisées dans l’audit.

## Migrations

- `010_live_captions_and_viewers.sql` : additive et sans modification des tables du direct.
- Tables : `live_caption_sessions`, `live_caption_cues`, `live_viewer_sessions`, `live_viewer_daily_stats`.
- Script d’annulation explicite disponible dans `backend/database/rollbacks`.

## Tests exécutés

- Syntaxe PHP des nouveaux services, contrôleur, routes, vue et cron : PASS.
- Tests PHP existants : 13/13 PASS.
- `flutter analyze` : PASS, aucune anomalie.
- `flutter test` : 60/60 PASS.
- `flutter build apk --debug` : PASS.
- Tests physiques trois langues : non exécutés.
- Tests avec deux ou trois appareils : non exécutés.
- Latence réelle des cues : non mesurée avant déploiement.

## Déploiement Hostinger

Transférer les fichiers listés dans le diff de la branche en conservant leur chemin relatif. Exécuter ensuite `php backend/bin/migrate.php` depuis le terminal Hostinger, ou importer uniquement la migration 010 via phpMyAdmin. Ne jamais transférer `.env`, mots de passe, tokens ou credentials Cloudflare.

## Limitations

- Le sous-titrage est manuel, pas une reconnaissance/traduction automatique.
- Le polling peut introduire environ trois secondes de retard, plus la latence réseau.
- Le compteur mesure des sessions actives approximatives, pas des personnes uniques.
- Le mode WebVTT préparé doit encore être raccordé complètement au formulaire des rediffusions.
- PASS interdit tant que FR/EN/RU et le compteur multi-appareils ne sont pas testés en production.
