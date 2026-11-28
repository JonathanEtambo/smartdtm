# SmartDTM — contrôle ciblé de l'upload vidéo (28 novembre 2026)

## Chemins établis par le code

Le fichier temporaire est fourni par PHP dans `$_FILES['video_file']['tmp_name']`. Sa localisation effective dépend de `upload_tmp_dir` (ou du répertoire temporaire système) **sur le serveur Web**. Le journal privé d'un upload réussi note son dossier temporaire réel.

L'original est déplacé par `move_uploaded_file()` vers `SMARTDTM_VIDEO_PRIVATE_ROOT/{tenant}/{année}/{mois}/{clé_aléatoire}.{extension}`. Par défaut, cette racine vaut `backend/storage/private/video-intake`, hors de la racine publique. Le worker CLI lit cette même clé et cette même configuration via `backend/bootstrap/app.php`. Une variable d'environnement propre au processus Web ou au Cron peut toutefois leur donner des racines différentes ; cette divergence n'est pas vérifiable sans accès serveur. La page administrateur de suivi affiche la racine Web ; `php backend/bin/vod-diagnose.php <TENANT_ID>` affiche celle du CLI, son chemin résolu et l'état des fichiers.

La vidéo distribuée n'est créée qu'après FFprobe/FFmpeg dans `SMARTDTM_VIDEO_PUBLIC_ROOT/uploads/replays/{tenant}/{année}/{mois}/{clé_aléatoire}.mp4`. La miniature est créée dans `SMARTDTM_VIDEO_PUBLIC_ROOT/uploads/replays/thumbnails/{tenant}/`. La présence d'une miniature ne prouve donc ni la présence de l'original dans la racine privée ni le passage du worker. Les lignes 2–5 du dump (`pending`, `encoding_started_at=NULL`, `video_url=NULL`) prouvent qu'aucun traitement n'avait été enregistré ; elles ne prouvent pas la cause du blocage.

## Corrections codées

- `UploadService` vérifie le code d'erreur PHP, l'activation des uploads, la limite `upload_max_filesize`, la validité de `tmp_name` via `is_uploaded_file()`, la présence et la lisibilité du temporaire, et l'égalité entre sa taille réelle et `$_FILES['size']`. Il crée la destination autorisée, vérifie l'espace et les droits, déplace le fichier, applique les permissions `0600` à l'original et revérifie présence, lisibilité et taille. Un échec déclenche le nettoyage du nouveau fichier partiel ou invalide et un code d'erreur explicite.
- Le contrôleur vérifie aussi `post_max_size` **avant le CSRF**, car PHP peut vider `$_POST` et `$_FILES` quand cette limite est dépassée. Il répond alors `413` et ne crée aucune ligne. Les autres erreurs de formulaire répondent `422`. Avant le commit, il revérifie l'original dans la racine privée et sa taille. Un échec SQL annule la transaction et nettoie seulement les fichiers créés par cette requête. L'échec de l'audit après le commit ne transforme plus un upload enregistré en réponse 500.
- Le formulaire distingue le transfert HTTP à 100 % de la confirmation serveur : il attend la redirection vers le suivi d'une vidéo créée avant d'afficher « Fichier enregistré sur le serveur ». Il affiche ensuite la préparation et, sur la page de suivi, la publication effective ou le motif d'échec. Une réponse 200 contenant à nouveau le formulaire n'est plus considérée comme un succès.
- Le diagnostic CLI indique le PHP CLI, son INI, ses limites, les racines privées/publiques, le dernier passage enregistré du worker et la présence, la lisibilité et la taille physique des originaux. Aucun changement au worker, à la migration, aux playlists ou à Flutter.

Fichiers modifiés : `backend/app/Services/UploadService.php`, `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/{form,preview}.php`, `backend/bin/vod-diagnose.php`. Fixtures de test local : `backend/tests/{upload_http_fixture,replay_http_fixture}.php`.

## Tests exécutés

Un MP4 de **3 114 802 octets**, déjà présent dans le dépôt (`assets/videos/previews/chbp_preview.mp4`), a été envoyé par un véritable POST multipart vers un serveur PHP local isolé. La fixture `UploadService` a répondu `201` uniquement après stockage ; le fichier privé a été retrouvé à la clé retournée avec **3 114 802 octets**. Le POST au contrôleur `ReplayController::store()` a répondu `303` vers `/admin/replays/1/preview`. La base SQLite de test contenait une ligne `processing/pending`, `encoding_started_at=NULL`, `video_url=NULL`, `original_file_bytes=3114802` et `actual_file_bytes=3114802` ; la page de suivi confirmait la présence et la taille. Le SHA-256 de l'original stocké est identique à celui du MP4 source.

Un POST sans fichier a répondu `422` sans nouvelle ligne. Avec `post_max_size=1M`, le même MP4 a répondu `413` sans nouvelle ligne. Un échec SQL simulé après le déplacement a répondu `500` : la transaction n'a pas ajouté de ligne et le nombre de MP4 privés est resté identique, démontrant le nettoyage du nouvel orphelin. Les lints PHP, la syntaxe JavaScript du formulaire, `video_storage_paths.php` et `video_processing.php` passent.

Après les derniers contrôles du service d'upload, un second essai HTTP local a confirmé que le MP4 de **3 114 802 octets** et le logo PNG du dépôt de **658 982 octets** sont tous deux présents sur disque avec la taille annoncée. La modification du service partagé ne casse donc pas le parcours local des miniatures.

Ces essais sont **locaux** et utilisent SQLite pour le contrôleur. Ils ne prouvent ni le stockage Hostinger, ni l'exécution du Cron, ni FFprobe/FFmpeg distants, ni la lecture Web/Flutter. FFprobe et FFmpeg ne sont pas disponibles dans l'environnement local de ce contrôle ; aucun MP4 public ni état `ready/published` n'est revendiqué.

## Diagnostic Hostinger à faire sur l'installation SmartDTM autorisée

Depuis SSH, remplacer les deux paramètres par le chemin et l'identifiant réellement vérifiés ; ces commandes sont en lecture seule :

```sh
cd /CHEMIN_ABSOLU/SMARTDTM/backend
command -v php
command -v ffprobe
command -v ffmpeg
php bin/vod-diagnose.php TENANT_ID_VERIFIE
crontab -l
```

Comparer `checks.video_worker.private_root` et `public_root` avec les racines affichées dans « Diagnostic technique » de `/admin/replays/{id}/preview`. Dans `checks.recent_media`, relever pour les ID 2–5 `original_file_exists`, `original_file_readable`, `original_file_bytes_on_disk`, `encoding_status`, `encoding_error` et les dates. Vérifier dans hPanel l'historique du Cron SmartDTM et lire `processing.log` sous la racine privée indiquée. Ne pas publier `.env`, les identifiants MySQL ou les chemins privés dans un ticket public.

Si les racines diffèrent entre Web et CLI, harmoniser leur configuration **SmartDTM uniquement** avant de relancer le worker. Si l'original est présent et le schéma vidéo 018 confirmé, exécuter une invocation contrôlée de `php /CHEMIN_ABSOLU/SMARTDTM/backend/bin/video-process.php` sous le compte du Cron, puis vérifier successivement `ready/published`, le MP4 public, l'URL HTTP, `/api/v1/replays`, la lecture Web et la lecture Flutter. Aucun de ces contrôles de production n'a été exécuté ici. Ne rien modifier dans Losambo Connect.
