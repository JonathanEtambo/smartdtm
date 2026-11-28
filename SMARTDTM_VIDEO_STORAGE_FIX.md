# SmartDTM — correctif de stockage vidéo (27 novembre 2026)

## Cause établie et portée

Le dépôt créait déjà le dossier d'origine et le dossier de sortie à la demande. Il manquait toutefois la vérification de leur écriture effective, du confinement des sous-dossiers existants (y compris les liens symboliques), de la taille après l'upload et de l'intégrité après le déplacement du MP4 traité. Le diagnostic CLI contrôlait un chemin public codé en dur au lieu de `SMARTDTM_VIDEO_PUBLIC_ROOT`. Ces défauts sont corrigés. **La cause des vidéos 2, 3 et 4 sur Hostinger reste inconnue** : ni leurs lignes MySQL, ni les fichiers, ni le Cron, ni les journaux serveur ne sont accessibles dans cet environnement.

## Dossiers et corrections

- Original privé : `SMARTDTM_VIDEO_PRIVATE_ROOT/<tenant>/<année>/<mois>/<nom-aléatoire>.<format>` ; défaut `backend/storage/private/video-intake`. Création récursive, segments contrôlés, vérification d'écriture, vérification du fichier et de sa taille après `move_uploaded_file()`.
- MP4 public : `SMARTDTM_VIDEO_PUBLIC_ROOT/uploads/replays/<tenant>/<année>/<mois>/<nom-aléatoire>.mp4` ; défaut `backend/public`. Création récursive par le worker, contrôle d'écriture et de l'intégrité du fichier après déplacement.
- Miniature : `SMARTDTM_VIDEO_PUBLIC_ROOT/uploads/replays/thumbnails/<tenant>/<nom-aléatoire>.<format>`. Création récursive par le service d'upload ; un fichier nouvellement envoyé est supprimé si l'enregistrement est rejeté ou si la transaction SQL échoue.
- Les racines doivent être absolues et distinctes. Une racine privée dans la racine publique, ou l'inverse, est refusée. Un fichier source résolu hors de la racine privée est refusé. Un échec d'upload empêche l'insertion en `processing` ; un échec après prise en charge par le worker donne `encoding_status=failed` et `status=failed`, avec une erreur technique en base et dans le journal privé.

Fichiers modifiés : `backend/app/Services/VideoStoragePaths.php`, `backend/app/Services/UploadService.php`, `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Services/VideoProcessor.php`, `backend/bin/vod-diagnose.php`. Test ajouté : `backend/tests/video_storage_paths.php`. Aucune migration ajoutée ou appliquée.

## Permissions, worker et Cron

Le dossier privé est créé en `0700` et les originaux en `0600` ; le PHP web et le PHP CLI doivent donc pouvoir y accéder avec le même compte système, ou avec une configuration d'accès équivalente validée par l'hébergeur. Les dossiers publics sont créés en `0755`, les médias en `0644` (sous réserve de l'umask). Ne pas utiliser `777`. La racine privée doit être hors du document root HTTP ; si l'installation expose `backend/`, sa règle `.htaccess` bloque déjà `/storage`, mais cette protection doit être vérifiée sur le serveur réel. La racine publique doit correspondre au document root qui sert `/uploads/replays/`.

Le worker `backend/bin/video-process.php` reste CLI uniquement. Son existence dans le dépôt est confirmée ; **son exécution sur Hostinger, le Cron, FFmpeg et FFprobe ne sont pas vérifiés**. La migration additive `018_smartdtm_video_worker_lifecycle.sql` est préparée dans le dépôt ; vérifier sa présence dans la base SmartDTM avant tout lancement du worker récent. Ne rien appliquer à Losambo Connect.

## Tests exécutés

- `php -l` : syntaxe valide pour les quatre fichiers PHP modifiés, le diagnostic et le nouveau test.
- `php backend/tests/video_storage_paths.php` : réussi (création récursive, racines absolues, rejet de traversée et de fichier hors racine).
- `php backend/tests/video_processing.php` : réussi (verrou, source invalide, reprise d'un travail interrompu, conservation des travaux actifs).
- Aucun upload HTTP de MP4, traitement FFmpeg, Cron Hostinger, statut des ID 2–4, réponse HTTP du MP4, réponse API VOD ni lecture Flutter n'a été validé. L'outil Web n'a pas pu accéder à l'API distante. Les MP4 présents dans le dépôt n'ont pas été présentés comme fichiers de recette autorisés.

## Opérations serveur restantes (lecture seule d'abord)

1. Sur **l'installation SmartDTM identifiée**, relever le chemin absolu du backend et les deux racines configurées ; vérifier le document root et l'utilisateur effectif des processus web et Cron. Exécuter `command -v php`, `php -v`, `command -v ffprobe`, `command -v ffmpeg`, puis `php /CHEMIN_ABSOLU/SMARTDTM/backend/bin/vod-diagnose.php <TENANT_ID_VÉRIFIÉ>`. Examiner les champs `schema_video_lifecycle`, `video_worker`, `recent_media` pour les ID 2–4. Ne publier aucun secret issu de `.env`.
2. Lire `processing.log` sous la racine privée, les erreurs PHP et l'historique du Cron. Vérifier en lecture seule `stat`/`ls -ld` sur les racines, les sous-dossiers et les originaux ; relever `status`, `encoding_status`, `encoding_error`, les dates de file/début/fin et la taille du fichier pour les ID 2–4. Ne changer aucun statut à la main.
3. Après confirmation des chemins, de l'utilisateur et du schéma, configurer le Cron avec **les chemins absolus constatés** : `/CHEMIN_ABSOLU/PHP_CLI /CHEMIN_ABSOLU/SMARTDTM/backend/bin/video-process.php`. Vérifier son code de sortie et son journal après une exécution contrôlée ; ne pas exposer le script par HTTP.
4. Utiliser un petit MP4 original autorisé sur un environnement SmartDTM autorisé. Vérifier successivement l'original privé et sa taille, la ligne `pending`, l'exécution du worker, `ready`/`published`, le MP4 public, sa réponse HTTP et `/api/v1/replays?language=fr`, puis sa lecture dans l'application. Cette recette est indispensable avant de déclarer l'incident résolu.
