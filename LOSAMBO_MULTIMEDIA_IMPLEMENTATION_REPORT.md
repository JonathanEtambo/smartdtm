# LosamboConnect — jalon multimédia

Date : 12 novembre 2026. Audit statique et modifications ciblées. Aucun `flutter run`, `flutter build`, `flutter test` ni appel réel à YouTube n'a été exécuté.

## Lecture intégrée

Le catalogue ouvre `YoutubePlayerScreen` avec l'ID numérique MySQL ; l'écran charge `/api/youtube/videos/{id}`, valide ensuite `youtube_video_id` (11 caractères) et transmet cet ID à l'IFrame officiel. Cette distinction est correcte. Android utilisait déjà `webview_flutter` avec un canal JavaScript, mais aucune lecture réelle sur appareil n'est attestée ; l'origine et les éventuelles erreurs d'intégration YouTube devront être contrôlées sur appareil.

Windows ouvre la vidéo officielle dans le navigateur système. La tentative d'intégration par `flutter_inappwebview 6.1.5` a échoué à la compilation sur la machine de développement faute de `nuget.exe`. Le téléchargement officiel de NuGet a échoué également. Le plugin, son enregistrement généré et sa dépendance ont été retirés pour rétablir une compilation Windows sans cet outil. La lecture à l'intérieur de la fenêtre Windows reste un objectif non réalisé ; elle nécessite une solution WebView2 dont les dépendances peuvent réellement être obtenues dans cet environnement.

Sources : [exigences du plugin essayé](https://pub.dev/packages/flutter_inappwebview), [configuration Windows](https://inappwebview.dev/docs/intro/).

## Directs YouTube

Chemin réel : chaîne active associée à une église → `SyncService::run('sync:live')` → contrôle des vidéos connues avec `videos.list` et découverte avec `search.list` (`part=snippet`, `channelId`, `eventType=live/upcoming`, `type=video`) → `Normalizer::video()` → tables `youtube_channels`/`youtube_videos` → `/api/youtube/live` → `YoutubeRepository` Flutter → onglet Directs. Le filtre SQL exige `live`, aucune fin et `last_checked_at` de moins de dix minutes. L'interface interroge PHP à l'ouverture et toutes les 60 secondes tant qu'elle est active ; elle n'appelle jamais Google directement.

Cause plausible corrigée : la sélection des 200 vidéos connues classait les plus anciennes vérifications en premier, même si elles étaient toutes `unknown`. Une chaîne avec beaucoup de candidats pouvait ne plus actualiser ses directs connus ; le SQL donne désormais priorité à `live`, puis `upcoming`, puis `unknown`. Les programmations apparaissent dans une section distincte de l'accueil. La découverte coûteuse reste bornée à une fois par 45 minutes et par chaîne. L'origine exacte d'un direct manqué en production reste inconnue sans état SQL et logs Cron ; aucun direct réel n'a été observé dans ce travail.

`backend/bin/youtube-sync.php` contient les actions `sync:videos`, `sync:live` et `sync:status`. `docs/YOUTUBE_SETUP.md` propose `sync:live` toutes les cinq minutes, compatible avec la fenêtre de dix minutes si les tâches se terminent. La présence du script ne prouve pas l'installation du Cron sur Hostinger. L'administration fournit déjà la synchronisation manuelle avec CSRF, les journaux, le quota et l'ajout d'une URL YouTube ; `manualVideo()` vérifie que `snippet.channelId` correspond à la chaîne enregistrée. Les erreurs de synchronisation sont enregistrées sous des codes sans secret.

Pour contrôler le serveur : vérifier que le Cron exécute `php /chemin/absolu/backend/bin/youtube-sync.php sync:live` toutes les cinq minutes, relever son code de sortie et les entrées `youtube_sync_logs`, puis comparer `youtube_videos.broadcast_type`, `last_checked_at`, `actual_end_at` et la réponse de `/api/youtube/live`. Adapter le chemin PHP et le chemin du projet à l'hébergement réel. La commande manuelle `sync:live` est disponible dans `docs/YOUTUBE_SETUP.md` ; ne pas la multiplier au risque d'épuiser le quota. Une erreur `YOUTUBE_UNAVAILABLE` côté serveur n'a pas été reproduite ni écartée ici.

## Mode hors ligne autorisé — architecture préparée

Le schéma actuel comprend `youtube_videos` et `replays` historiques, mais aucune table dédiée aux originaux téléchargeables. Le futur contrat devra représenter deux sources distinctes : `YOUTUBE` avec `youtube_video_id` et lecture en ligne par IFrame, et `HOSTED` avec un original fourni par l'église, un identifiant de stockage opaque, l'église propriétaire, MIME, taille, SHA-256, droit de distribution et droit hors ligne. Aucun fichier `HOSTED` vérifié n'est disponible dans ce dépôt ; aucun téléchargement n'a été implémenté.

Proposition pour le prochain jalon : table `media_assets` associée à une église et éventuellement à une vidéo YouTube, sans URL de flux YouTube ; `GET /api/media-assets` pour les métadonnées autorisées, `GET /api/media-assets/{id}/download` après contrôle des droits et de l'authentification, avec HTTPS et vérification MIME/taille ; Flutter stocke l'original dans le répertoire privé persistant, compare SHA-256, suit progression et espace utilisé, permet reprise si le serveur accepte Range, annulation et suppression. Une politique de révocation et une limite de stockage devront être définies avant l'implémentation. Aucun média YouTube n'est extrait, mis en cache ou téléchargé par ce mécanisme.

## Vérifications manuelles restantes

```powershell
flutter pub get --offline
flutter --no-version-check analyze --no-pub
flutter --no-version-check test --no-pub test/youtube_test.dart --dart-define=FLUTTER_TEST=true
php backend/tests/youtube.php
flutter run -d windows --dart-define=APP_ENV=production
flutter run -d android --dart-define=APP_ENV=production
```

Sur Windows, vérifier qu'une vidéo publique et une rediffusion s'ouvrent dans le navigateur après sélection dans l'application. Sur Android, tester la lecture intégrée, la pause/reprise, le plein écran, les erreurs d'intégration et le retour au catalogue. Pour les directs, observer une diffusion publique réelle du début jusqu'à la rediffusion après synchronisation ; vérifier les journaux Cron et les états SQL. Les tests simulés ne prouvent pas la lecture ni la détection réelles.
