# SmartDTM — publication directe des MP4

28 novembre 2026. **Code local préparé ; publication Hostinger et lecture Web/Flutter non encore vérifiées.** Aucun fichier, Cron, compte ou statut de production n'a été modifié pendant ce travail.

## Cause et fonctionnement

Le diagnostic SSH transmis par l'administrateur confirme que les originaux 2 à 8 existent, sont lisibles et ont la taille attendue. Ils restent `encoding_status=pending`, sans démarrage enregistré du worker. Dans le PHP CLI actuel, `ffprobe` et `ffmpeg` terminent avec `exit_127`. L'ancien parcours ne peut donc pas finaliser ces vidéos dans cette configuration.

`SMARTDTM_DIRECT_MP4=true` est le mode par défaut. L'envoi passe toujours par `UploadService` et conserve l'original privé. Le mode direct n'accepte que l'extension et le MIME MP4, puis `Mp4Inspector` lit les boîtes ISO BMFF par portions : limites de taille, `ftyp`, `moov`, `mdat`, piste vidéo `avc1` avec `avcC`, piste audio éventuelle `mp4a` avec descripteur MPEG-4 Audio/AAC, tables `stsz` et volume d'échantillons cohérent avec `mdat`. Ce contrôle rejette des cas incomplets ou incompatibles connus. Il **ne certifie pas le décodage intégral**, les index de chaque échantillon ni la lecture sur chaque appareil. Un MP4 accepté peut encore échouer sur un lecteur ; la recette réelle reste indispensable.

Après validation, `DirectMp4Publisher` copie par flux sous un nom déterministe dans `public/uploads/replays/<tenant>/<année>/<mois>/`, vérifie taille et SHA-256, puis renomme le fichier temporaire dans le même dossier. La destination existante n'est réutilisée que si son empreinte correspond. La base reçoit le chemin local `/uploads/replays/...mp4` ; les API du dépôt le présentent sous l'origine HTTPS SmartDTM. L'enregistrement SQL se fait seulement après la vérification du fichier public. En cas d'échec avant l'INSERT, aucune ligne `processing` n'est créée. Si l'INSERT échoue, le nouveau fichier public et l'original de ce nouvel envoi sont nettoyés. Les originaux historiques ne sont jamais supprimés par « Finaliser directement ce MP4 ».

Une publication immédiate confirmée enregistre `status=published`, `requested_status=published`, `encoding_status=ready`, `media_verified_at`, `video_url`, `output_file_bytes`, `output_sha256`, `media_version` et `encoded_at`. Un brouillon ou une publication différée conserve le statut demandé, avec `encoding_status=ready`. Le mode direct ne crée pas de ligne `pending`. Le lecteur public et le catalogue conservent leurs filtres de droits, de date, de locataire et de fichier présent. Les playlists et traductions restent liées à la même ligne.

## Vidéos 2 à 8 et ancien Cron

Après déploiement, ouvrir `/admin/replays/<ID>/preview`, vérifier la présence et la taille de l'original, puis utiliser **Finaliser directement ce MP4**. L'action exige `replays.manage`, une session administrateur et le jeton CSRF ; elle refuse un original absent, un MP4 non conforme ou des droits non confirmés. Elle conserve l'ID, les traductions et les associations aux playlists. La vidéo 1 n'a pas d'original privé selon le diagnostic reçu et ne relève pas de cette action.

Le script `bin/video-process.php` quitte sans traiter de vidéo quand le mode direct est actif. Après avoir vérifié que la nouvelle version est déployée et que le mode vaut `true` sur **SmartDTM seulement**, désactiver la tâche Cron vidéo correspondante dans hPanel. Ne pas désactiver d'autres tâches Cron. `SMARTDTM_DIRECT_MP4=false` maintient l'ancien parcours si un environnement doté de FFmpeg en a encore besoin.

## Fichiers modifiés

- Configuration et upload : `backend/config/config.php`, `backend/.env.example`, `backend/app/Services/UploadService.php`.
- Inspection et copie : `backend/app/Services/Mp4Inspector.php`, `backend/app/Services/DirectMp4Publisher.php`.
- Administration : `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/form.php`, `backend/app/Views/admin/replays/preview.php`, `backend/public/index.php`.
- Compatibilité Cron et diffusion : `backend/bin/video-process.php`, `backend/public/uploads/replays/.htaccess`, `.gitignore`.
- Tests locaux : `backend/tests/direct_mp4.php`, `backend/tests/direct_finalize.php`, `backend/tests/replay_http_fixture.php`.

Aucune migration SQL nouvelle. Les colonnes utilisées sont déjà présentes dans le diagnostic de la base SmartDTM transmis le 28 novembre. Ne pas appliquer ces modifications à Losambo Connect.

## Tests effectués

- `php backend/tests/direct_mp4.php` : copie d'un MP4 déjà présent dans le dépôt, taille et SHA-256, reprise idempotente, refus d'un fichier tronqué et d'un `hvc1` déclaré : **réussi**. Ce fichier sert uniquement de fixture locale ; ses droits de publication sur Hostinger n'ont pas été établis.
- `php backend/tests/direct_finalize.php` : original privé existant et ligne SQLite `pending` deviennent fichier public vérifié et ligne `ready/published` : **réussi**.
- `php backend/tests/vod_catalog.php`, `vod_playlists.php`, `public_home.php`, `public_playlist.php`, `admin_playlist_views.php`, `video_processing.php`, `video_storage_paths.php` : **réussis**.
- Analyse syntaxique PHP des fichiers modifiés : **réussie**.
- Un serveur HTTP PHP local a été démarré, mais le bac à sable a refusé la connexion à `127.0.0.1` ; **aucun POST HTTP local n'a été validé**. Aucun nouveau MP4 n'a été envoyé à Hostinger. Aucun HEAD/Range public, visionnage Web, Windows ou Android n'a été vérifié.

## Déploiement et recette sur l'installation SmartDTM autorisée

1. Déployer les fichiers PHP, la configuration, le formulaire, la page de suivi et le fichier `.htaccess` ci-dessus dans **l'installation SmartDTM**. Confirmer que le dossier public configuré correspond à celui réellement servi par le domaine. Mettre `SMARTDTM_DIRECT_MP4=true` dans sa configuration si cette valeur était explicitement désactivée. Garder les anciens originaux privés.
2. Vérifier sur le serveur que les dossiers publics sont inscriptibles par PHP, que `.htaccess` est pris en compte, et que le serveur fournit `Content-Type: video/mp4`. La livraison statique doit accepter `Range: bytes=0-1023` et répondre `206 Partial Content` avec `Content-Range`; vérifier avec `curl -I 'https://live.fermekilo6.com/uploads/replays/…mp4'` et `curl -i -H 'Range: bytes=0-1023' -o /dev/null -D - 'https://live.fermekilo6.com/uploads/replays/…mp4'` après une publication réelle. Ne pas utiliser les chemins privés dans l'URL.
3. Publier un **nouveau MP4 original autorisé**, vérifier le succès du POST, l'existence et la taille privée et publique, les colonnes `ready/published` dans la base SmartDTM, puis `GET /api/v1/replays?language=fr` et la lecture HTML5. Vérifier que l'élément apparaît dans sa playlist VOD.
4. Finaliser un ID historique en `pending`, de préférence l'ID 8 après contrôle des droits et de la source, puis répéter les vérifications. Si le contrôle MP4 refuse la source, conserver sa ligne et son original, et relever le code privé de l'erreur.
5. Vérifier la même URL et la lecture sur Windows et Android avec des builds configurés pour cette API. Ne déclarer le jalon terminé qu'après lecture réelle sur les deux plateformes.
6. Une fois le mode direct confirmé sur le serveur, désactiver uniquement la tâche Cron `video-process.php` SmartDTM. Vérifier qu'aucune autre tâche n'est touchée.

La réponse HTTP réelle, la lecture vidéo et le comportement `Range` du serveur Hostinger restent **non confirmés**. Le diagnostic précédent a aussi relevé deux colonnes manquantes dans `channels` ; ce problème est distinct de la publication MP4 et n'a pas été modifié ici.
