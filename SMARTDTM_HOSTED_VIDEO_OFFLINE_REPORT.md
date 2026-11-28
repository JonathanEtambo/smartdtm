# SmartDTM — publication vidéo et préparation de la lecture hors connexion

Contrôle du 25 novembre 2026. **Jalon non terminé.** Aucun déploiement, aucune migration et aucun changement de donnée n'ont été faits sur la production. Les changements Git préexistants ont été conservés.

## 1. Audit initial

Le backend disposait d'un formulaire de rediffusion, d'un upload MP4, de playlists VOD séparées de YouTube et d'un catalogue public filtré. `media_kit` était présent pour Android et Windows. Le téléchargement du détail vidéo était désactivé. `AuthService` et la session PHP existants servent l'administration ; aucun parcours complet de compte fidèle avec jeton API n'est disponible. L'upload utilisait `move_uploaded_file` vers `public/uploads/replays` et ne vérifiait pas les codecs.

## 2. Architecture retenue

Fichier original → stockage privé `backend/storage/private/video-intake` → ligne `replays` avec `encoding_status=pending` → worker CLI → contrôle `ffprobe` → copie si MP4 H.264/AAC compatible, sinon transcodage FFmpeg → contrôle du résultat, taille et SHA‑256 → renommage vers `public/uploads/replays/{tenant}/...mp4` → publication demandée. Les racines privées et publiques sont configurables séparément et le code refuse une racine privée sous le dossier public. L'API publique ne retourne pas la clé du fichier original.

Le flux de téléchargement protégé n'est pas activé : il attend un service de comptes fidèles capable d'émettre un jeton et une autorisation propres à chaque vidéo. Le streaming public et le téléchargement autorisé restent deux parcours distincts dans le code client.

## 3. Formats d'entrée

Le formulaire accepte **MP4, MOV, MKV, AVI et WebM** par paire extension/MIME reconnue par `finfo`. Les types ambigus ou invalides sont rejetés. La validation des flux vidéo/audio dépend ensuite de `ffprobe` dans le worker. Accepter le conteneur en entrée ne garantit ni son traitement ni sa publication.

## 4. Stratégie de transcodage

`backend/bin/video-process.php` traite **un seul travail par invocation** depuis CLI/Cron, jamais dans la requête HTTP. Le worker utilise `proc_open` avec un tableau d'arguments, sans concaténation shell. Il limite FFmpeg à 1–4 threads (2 par défaut), produit MP4 H.264/AAC et vérifie la sortie. Le MP4 déjà compatible est copié sans réencodage. Les erreurs passent en `failed`, restent non publiques et peuvent être relancées par un administrateur.

FFmpeg/ffprobe ne sont pas trouvés dans le `PATH` de cette machine de développement. **Aucun transcodage réel n'a été exécuté.** Sur un hébergement sans ces outils, il faut un worker séparé ou convertir avant l'upload. Le script préparé n'est pas une preuve de capacité du serveur distant.

## 5. Formulaire d'administration

Le formulaire existant s'intitule maintenant « Publier une vidéo ». Il comporte titre, description, fichier ou URL hébergée, miniature, catégorie, playlist, date, statut demandé, confirmation des droits et autorisation de téléchargement. CSRF et permission `replays.manage` restent obligatoires. Les dates, la chaîne, le programme et la catégorie sont validés côté serveur, avec isolation par locataire. Fichier et URL simultanés sont refusés. Une vidéo téléversée reste en traitement jusqu'à la validation du worker.

## 6. Fichiers originaux

Noms aléatoires générés par le serveur, dossiers privés à permissions réduites, taille limitée par `UPLOAD_MAX_VIDEO_MB`, contrôle d'espace disque et suppression du fichier reçu si la transaction de création échoue. Les originaux sont **conservés** après traitement ; aucune suppression automatique n'a été définie sans politique de sauvegarde et de conservation validée. Le téléversement par morceaux n'est pas implémenté. `upload_max_filesize`, `post_max_size`, limite du serveur Web et bande passante sont à contrôler avant usage de gros fichiers.

## 7. API vidéo

Le catalogue et le détail exigent `published`, `encoding_status=ready`, droits et média vérifiés, dates valides et URL MP4/HLS autorisée. Le filtrage précède la pagination SQL. Taille de sortie, SHA‑256 et version média sont exposées pour les vidéos traitées. Le détail utilise une liste blanche de colonnes et n'expose plus `original_storage_key`, chemin serveur ni erreur de traitement. Le catalogue vide reste un état valide.

## 8. Playlists

Les tables `smartdtm_vod_playlists` et `smartdtm_vod_playlist_items` de la migration 015 demeurent séparées de `youtube_videos`. L'administration peut associer des vidéos hébergées ; l'API publique ne renvoie que les éléments publiés et prêts. Aucun contenu YouTube terminé n'est importé automatiquement.

## 9. Téléchargement

`PrivateVideoDownloader` est un composant **préparé mais non branché à l'interface**. Il exige un compte, un jeton en mémoire, une URL HTTPS de l'origine API autorisée, une taille, un SHA‑256 et une version de média. Il refuse les redirections, les HTTP non 200/206, les MIME inattendus, les `Content-Range` incohérents et les octets au-delà de la taille attendue. Il reprend un `.part` avec `Range`, ou recommence proprement si le serveur ignore `Range`. La progression vient des octets reçus ; l'annulation peut garder ou éliminer le fichier partiel. L'API de délivrance des autorisations n'existe pas encore.

## 10. Stockage privé Android

`OfflineVideoStore.forCurrentDevice()` utilise `getApplicationSupportDirectory()` et un sous-dossier `smartdtm/offline-v1`. Sur Android, cette API pointe vers l'espace de fichiers privé de l'application selon [path_provider](https://pub.dev/documentation/path_provider/latest/path_provider/getApplicationSupportDirectory.html). Aucun MediaStore, dossier galerie ou permission de stockage global n'est utilisé dans ce composant. Ce chemin n'a pas été contrôlé sur un appareil Android réel.

## 11. Stockage privé Windows

La même API fournit un dossier de données applicatives, distinct du répertoire d'installation et du dossier Téléchargements. Le nom de l'exécutable SmartDTM et le sous-dossier dédié séparent ces données de Losambo Connect. Le chemin exact et ses ACL n'ont pas été contrôlés sur Windows pendant ce jalon.

## 12. Chiffrement

**Non implémenté.** Le stockage privé et le SHA‑256 assurent séparation applicative et intégrité, pas confidentialité cryptographique ni DRM. Il faut choisir et valider une bibliothèque de chiffrement authentifié, un stockage de clé Android Keystore et un mécanisme Windows tel que DPAPI avant de prétendre à une protection contre la copie. Aucun secret universel n'a été placé dans les assets Flutter.

## 13. Gestion des clés

Aucun schéma de clés n'est activé. La politique de rotation, de perte de clé et de réinstallation reste à définir avec l'authentification fidèle. Le composant actuel ne promet pas une lecture exclusivement possible dans SmartDTM face à un utilisateur contrôlant son appareil.

## 14. Lecture hors connexion

Le magasin local crée un fichier `.part`, puis ne le renomme en `.mp4` complet qu'après vérification de la taille et du SHA‑256. Le détail local est enregistré atomiquement en JSON. La liste ne montre pas de fichier incomplet ; `verifiedPlaybackPath` revérifie l'intégrité avant lecture. Les dossiers sont séparés par un hash du locataire et du compte. **Aucun écran « Mes téléchargements » ni lecture hors réseau n'est activé**, faute de compte fidèle réel et de fichier autorisé distribué par le serveur.

## 15. Lecteur `media_kit`

Le lecteur hébergé existant accepte une source MP4/HLS, affiche progression, volume et bouton « Relire la vidéo » et ne lance pas un autre titre automatiquement. Le stockage local fournit un chemin vérifié compatible avec une future ouverture par ce lecteur. Ce raccordement UI et les essais natifs hors connexion restent à faire ; une compilation Windows ne prouve pas la lecture.

## 16. Contrôle d'accès

L'administration utilise session, CSRF, permission et locataire. Aucun compte administrateur n'a été supprimé ou transformé en compte fidèle. Aucune route de téléchargement protégée n'a été ouverte sans authentification fidèle. Le bouton de téléchargement du détail reste inactif ; il n'apparaît que lorsque les métadonnées indiquent un MP4 autorisé avec taille, SHA‑256 et version. La navigation invitée du catalogue public est préservée.

## 17. Fichiers créés

- `backend/database/migrations/016_smartdtm_video_processing.sql`
- `backend/app/Services/VideoProcessor.php`
- `backend/app/Services/VideoStoragePaths.php`
- `backend/bin/video-process.php`
- `backend/tests/video_processing.php`
- `lib/features/replays/data/offline_video_store.dart`
- `lib/features/replays/data/private_video_downloader.dart`
- `test/offline_video_store_test.dart`
- `test/private_video_downloader_test.dart`
- Ce rapport.

## 18. Fichiers modifiés

`backend/app/Services/UploadService.php`, `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/form.php`, `backend/app/Views/admin/replays/preview.php`, `backend/app/Repositories/ContentRepository.php`, `backend/app/Repositories/VodPlaylistRepository.php`, `backend/public/index.php`, `backend/config/config.php`, `backend/.env.example`, `backend/tests/vod_catalog.php`, `backend/tests/vod_playlists.php`, `lib/features/replays/domain/media_models.dart`, `lib/features/replays/data/replay_dto.dart`, `lib/features/home/presentation/screens.dart`, `.gitignore`.

## 19. Migrations

Appliquer **015 puis 016** uniquement à une base SmartDTM identifiée et sauvegardée, après revue de schéma. 016 ajoute la clé privée de l'original, format et taille d'entrée, état et erreur d'encodage, statut demandé, taille/SHA‑256/version de sortie et date d'encodage. Aucune migration n'a été exécutée ici ni sur la production Losambo Connect.

## 20. Tests réellement exécutés

- `php backend/tests/video_processing.php` : PASS, rejet d'une clé privée dangereuse et absence de publication.
- `php backend/tests/hosted_replay_policy.php` : PASS.
- `php backend/tests/vod_catalog.php` : PASS, y compris non exposition de la clé du fichier original.
- `php backend/tests/vod_playlists.php` : PASS.
- `php -l` sur le worker, le contrôleur, le repository, le routeur et les services modifiés : aucune erreur.
- `flutter test --no-pub` : **129 tests réussis**.
- `dart analyze` sur les fichiers Flutter modifiés et les nouveaux tests : aucune anomalie.
- `flutter build windows --debug --no-pub` : succès ; `smartdtm.exe` généré après les changements de ce jalon. Cela ne valide aucune lecture multimédia.
- Tests simulés du stockage : fichier incomplet ignoré, altération détectée, isolation de compte, suppression.
- Tests simulés du téléchargeur : reprise HTTP 206 avec `Range`, vérification SHA‑256 et refus sans jeton. Ces tests n'impliquent aucun serveur réel.

## 21. Tests non exécutés

Pas d'upload réel MP4/MOV/MKV/AVI/WebM par formulaire, de FFmpeg/ffprobe réel, de worker sur le serveur, de migration MySQL, de fichier original publié, de téléchargement avec un compte fidèle réel, de lecture MP4/HLS sur Android, de lecture hors réseau sur Android/Windows, de vérification galerie/Téléchargements, de mesure du redimensionnement Windows ni de test cryptographique. Aucun appareil Android n'était disponible lors du contrôle précédent.

## 22. Risques de sécurité et d'exploitation

- Un MP4 servi publiquement pour le streaming peut être copié par un utilisateur avancé ; le drapeau de téléchargement ne constitue pas un DRM.
- Sans chiffrement, un utilisateur ayant accès aux fichiers privés de l'appareil peut lire une copie locale. Le stockage par compte limite les accès par l'interface, pas ceux d'un utilisateur contrôlant le système de fichiers.
- PHP/HTTP multipart ne convient pas nécessairement aux gros fichiers sur l'hébergement actuel. Contrôler quota, sauvegarde, coût de transfert, `Range`, MIME, HTTPS et éventuel CDN.
- Un worker interrompu avec état `running` nécessite une reprise opérationnelle surveillée ; aucun ordonnanceur ou alerte de production n'a été configuré.
- La publication dépend de la présence d'FFmpeg/ffprobe, de leurs codecs et des permissions de fichiers sur le serveur SmartDTM.

## 23. Limitations et état distant

Le 25 novembre 2026, `GET /api/v1/health` répond 200, `GET /api/v1/replays` sans langue et `GET /api/v1/channels` répondent 500, `GET /api/v1/replays?language=fr` répond 200 avec `data=[]`, et l'ancienne URL MP4 connue répond encore 404 à `HEAD`. La requête de l'accueil a expiré lors de ce contrôle ; son statut actuel n'est pas affirmé. Le code déployé n'a pas été modifié. Les journaux serveur et la base de production ne sont pas accessibles. L'avertissement `language` avait été observé précédemment mais n'a pas été reproduit dans une nouvelle réponse détaillée aujourd'hui.

Le critère principal n'est pas atteint : aucune vidéo originale n'a été publiée, récupérée, téléchargée et lue hors connexion sur Android et Windows. L'authentification fidèle, son API de téléchargement, l'UI « Mes téléchargements », le chiffrement et les essais natifs restent à réaliser. Le formulaire générique d'édition d'une rediffusion existante ne gère pas encore toutes les traductions, la confirmation des droits et le rattachement à une playlist ; ces modifications demandent une extension ciblée de l'administration existante.

## 24. Déploiement et configuration de recette

1. Choisir une infrastructure **SmartDTM indépendante** ; vérifier `SMARTDTM_API_BASE_URL`, `SMARTDTM_VOD_API_BASE_URL`, `SMARTDTM_VOD_SITE_URL`, `SMARTDTM_YOUTUBE_API_BASE_URL`, `SMARTDTM_PLAYER_ORIGIN`, `SMARTDTM_VIDEO_PRIVATE_ROOT`, `SMARTDTM_VIDEO_PUBLIC_ROOT`, les comptes et le stockage, sans toucher à Losambo Connect.
2. Sauvegarder la base et les médias de test. Appliquer 015 puis 016 en test, pas sur la production existante. Vérifier les colonnes, permissions et le document root `backend/public`.
3. Installer et vérifier FFmpeg/ffprobe sur le worker, renseigner `SMARTDTM_FFMPEG_BIN`, `SMARTDTM_FFPROBE_BIN`, `SMARTDTM_TRANSCODE_THREADS`, puis exécuter `php backend/bin/video-process.php` via Cron à faible fréquence. Surveiller `backend/storage/private/video-intake/processing.log`, les états `pending/running/failed` et les fichiers orphelins. [PHP documente](https://www.php.net/manual/en/function.proc-open.php) l'exécution directe par tableau d'arguments.
4. Publier un original aux droits confirmés sur ce test. Contrôler sa taille, ses codecs, sa miniature, ses droits, le statut `ready`, l'URL 200/206 avec `Range` et `video/mp4`, le catalogue, le détail et les playlists. Refaire les contrôles HTTP 500/404 avec les journaux du serveur.
5. Implémenter et tester les comptes fidèles et une route de téléchargement qui vérifie session, tenant, vidéo, droits, format, taille et SHA‑256. Définir la politique de déconnexion/changement de compte et une éventuelle licence. Raccorder alors le téléchargeur et « Mes téléchargements ».
6. Décider si une confidentialité cryptographique est requise. Si oui, implémenter et tester clés Android/Windows et lecture déchiffrée contrôlée avant de revendiquer cette protection.
7. Faire la recette avec un véritable MP4 original sur Android et Windows : streaming, téléchargement privé, coupure réseau, reprise, annulation, lecture locale, pause, progression, plein écran, fin, relecture, absence d'enchaînement, redimensionnement et absence de fichier dans les dossiers publics. Consigner les appareils, l'URL, la version du média et les résultats exacts.

**Ne pas déclarer ce jalon terminé avant cette recette.**
