# LosamboConnect — diagnostic JDev Etambo TV et lecture Windows

Mis à jour le 13 novembre 2026. Revue du code et lecture publique des endpoints. Aucun appel à YouTube Data API, aucune écriture sur le serveur, aucune compilation Flutter et aucun test lourd exécutés.

## Preuves obtenues

À 11:10:45 UTC, `GET https://live.fermekilo6.com/api/youtube/live` a répondu HTTP 200 avec `success=true`, `data=[]`, `total=0`, `sync_enabled=true` et `last_synced_at=2026-11-11T12:42:01Z`. `GET /api/youtube/channels` a répondu avec la chaîne interne `id=1`, nom `JDev Etambo Tv`, ID officiel `UCXoCHuLYaD_jRFFNdqOVqsg`, `church_id=1`, mais toujours la même dernière synchronisation du 11 novembre. Le serveur n'a donc pas produit de direct à afficher ; Flutter ne peut pas en inventer un. L'API annonçait `sync_state=ready` malgré environ 22 heures sans synchronisation réussie.

Nouvelle vérification le 13 novembre à 14:58:19 UTC : `/api/youtube/live` répond toujours `data=[]`, `sync_state=ready` et `last_synced_at=2026-11-11T12:42:01Z`. La dernière synchronisation affichée remonte alors à environ 50 heures. Cela confirme que le correctif local de santé `stale` n'était pas encore déployé et que le serveur ne rapporte toujours aucune synchronisation réussie plus récente.

La raison précise du retard n'est pas encore démontrée : Cron absent, tâche en échec, quota, problème de réseau Google, ou direct public absent des résultats `search.list` sont encore possibles. Nous n'avons pas accès aux journaux Cron, aux lignes MySQL ni à la clé côté serveur. La propriété du direct signalé par rapport à l'ID officiel de la chaîne n'a pas été vérifiée.

## Chemin et corrections

`backend/app/Services/YouTube/SyncService.php` exécute `sync:live` : contrôle des IDs connus via `videos.list`, puis découverte contrôlée via `search.list` avec `channelId`, `eventType=live`, `type=video`, `part=snippet`. `Normalizer::video()` classe les états ; `YouTubeRepository.php` enregistre MySQL puis `/api/youtube/live` sélectionne uniquement les directs confirmés et vérifiés depuis moins de dix minutes. `lib/features/youtube/data/youtube_repository.dart` lit l'enveloppe PHP ; `youtube_catalog_screen.dart` filtre défensivement `live` non périmé.

Le filtrage de dix minutes est cohérent avec le Cron proposé toutes les cinq minutes, mais exclut normalement une chaîne non synchronisée depuis 22 heures. Le SQL qui sélectionne au plus 200 vidéos connues donne désormais priorité aux directs et aux programmations. Le statut de santé PHP devient `stale` après 15 minutes sans synchronisation réussie ; Flutter l'affiche comme données anciennes. Des journaux limités à la chaîne, au nombre de résultats et au nombre de directs confirmés ont été ajoutés à la synchronisation et à l'écran Flutter. Ils n'incluent aucune clé.

Une commande CLI `diagnose:live <channel_id>` a été ajoutée à `backend/bin/youtube-sync.php`. Pour une seule chaîne active, elle effectue au maximum une recherche officielle `live`, vérifie les IDs renvoyés avec `videos.list`, compare les états à MySQL et affiche les raisons d'exclusion sans modifier la table vidéo. Elle utilise le verrou et le budget de quota existants. Un test simulé couvre un direct trouvé par Google et absent de MySQL ; il n'a pas été exécuté.

L'administration possède déjà une action `sync:live` par chaîne, protégée par session, rôle, CSRF, limitation de débit et budget de quota. Une nouvelle action « Vérifier un direct YouTube » accepte une URL officielle ou un ID, confirme via `videos.list` que la vidéo appartient à la chaîne et qu'elle est effectivement `live`, puis la stocke dans MySQL. Elle rejette les programmations, les vidéos privées, les vidéos d'autres chaînes et les directs terminés. Elle sert à distinguer un échec de découverte d'un échec d'affichage ; le Cron reste nécessaire pour les prochains directs.

## Lecture Windows

`YoutubePlayerScreen` reçoit l'ID numérique local, charge `/api/youtube/videos/{id}`, valide `youtube_video_id` puis ouvre la vidéo officielle. Android dispose de l'IFrame intégré ; les erreurs d'intégration 101/150 et d'origine 153 sont désormais distinguées dans l'interface. Windows utilise actuellement `url_launcher` et le navigateur système. L'essai d'intégration `flutter_inappwebview` a échoué à la compilation faute de `nuget.exe` ; le téléchargement de cet outil a également échoué. Le plugin a été retiré pour que Windows reste compilable. La lecture **dans la fenêtre Flutter Windows n'est pas résolue**. L'intégration WebView2 exige une chaîne d'outils et des dépendances natives accessibles ; aucun contournement par extraction vidéo n'a été ajouté.

## Vérification sur le serveur

1. Confirmer le Cron Hostinger qui exécute `sync:live` toutes les cinq minutes avec le PHP CLI et le chemin absolu corrects. Vérifier le code de sortie de la dernière exécution et les permissions du dossier de stockage YouTube.
2. Consulter `youtube_sync_logs` pour la chaîne `id=1` : `action`, `started_at`, `ended_at`, `errors`, `new_lives_detected`. Comparer la date au temps UTC actuel.
3. Exécuter une seule fois `php /chemin/absolu/backend/bin/youtube-sync.php diagnose:live 1` avec la même configuration que le site. Si la recherche confirme un direct absent de MySQL, lancer l'action administrative `sync:live` pour cette chaîne et contrôler sa réponse.
4. Contrôler `youtube_videos` pour `channel_id=1` : `youtube_video_id`, `broadcast_type`, `actual_start_at`, `actual_end_at`, `last_checked_at`, `is_embeddable`. Comparer ensuite `GET /api/youtube/live` à l'onglet Flutter.
5. Si la recherche officielle est vide, vérifier la visibilité publique du direct et son véritable ID de chaîne. Si elle échoue, relever seulement le code d'erreur de quota/réseau et les journaux PHP, sans partager `.env` ni la clé.

## Vérifications locales non exécutées

```powershell
php backend/tests/youtube.php
flutter --no-version-check analyze --no-pub
flutter --no-version-check test --no-pub test/youtube_test.dart --dart-define=FLUTTER_TEST=true
flutter run -d windows --dart-define=APP_ENV=production
flutter run -d android --dart-define=APP_ENV=production
```

`php -l` a réussi pour `YouTubeRepository.php`, `SyncService.php` et `youtube-sync.php`. Aucune lecture réelle sur Windows ou Android ni observation d'un direct réel après synchronisation n'a été validée.
