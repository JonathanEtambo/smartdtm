# SmartDTM — médias, directs et annonces

Date : 26 novembre 2026. Périmètre : dépôt SmartDTM, contrôles HTTP publics en lecture seule, et builds locaux. **Le jalon multimédia n'est pas terminé** : aucun MP4 publié n'est actuellement renvoyé par l'API publique et le téléchargement fidèle n'a pas d'autorisation serveur opérationnelle.

## État des validations

| Élément | Codé | Testé localement | Déployé / serveur | Android | Windows |
| --- | --- | --- | --- | --- | --- |
| Catalogue MP4/HLS hébergé et URL relative normalisée | Oui | PHP et Flutter | Correctif de ce jalon non déployé ; `data=[]` sur le serveur | Lecture non testée | État vide affiché ; lecture non testée |
| Playlists VOD distinctes de YouTube | Oui, préexistant ; présentation enrichie | Test PHP | Migration et contenu distants non vérifiés | Non vérifié | Aucun contenu à montrer |
| Lecteur `media_kit` | Préexistant | Analyse et compilation Windows | Sans média publié | Non testé | Aucune lecture possible |
| Annonce sur l'accueil | Oui, avec relance et pause en arrière-plan | Tests Flutter | Une annonce publique et son image répondent HTTP 200 | Build bloqué par DNS Gradle | **Texte de l'annonce réellement affiché** |
| Directs YouTube | Préexistant | UI Windows observée | `/api/youtube/live` : 200, vide, `stale=true` | Build bloqué par DNS Gradle | Aucun direct actif ; programmation ancienne marquée « État à confirmer » |
| Compte fidèle, téléchargement privé et chiffrement | Non raccordés | Tests unitaires du stockage préexistant uniquement | Non déployés | Non testé | Non testé |

« Codé » décrit le dépôt. « Déployé / serveur » ne vaut validation que pour les requêtes HTTP réellement effectuées. Une compilation ne prouve ni la lecture d'une vidéo ni la réception des données sur un appareil.

## 1. Diagnostic de la chaîne vidéo

Le formulaire `ReplayController` stocke l'original téléversé dans `storage/private/video-intake`, crée une ligne `replays` avec `encoding_status=pending` et `status=processing`, et conserve le statut demandé. Le worker CLI `video-process.php` passe à `running`, vérifie le média avec FFprobe, copie le MP4 compatible ou le transcode avec FFmpeg, calcule taille et SHA-256, place le MP4 dans `public/uploads/replays/<tenant>/<année>/<mois>/`, puis met `encoding_status=ready` et le statut demandé (`published`, `scheduled`, etc.). En échec, il enregistre `failed` et un code d'erreur. L'administration affiche le statut et l'erreur dans sa prévisualisation.

L'API filtre **avant pagination** sur le locataire, `published`, `ready`, droits confirmés, média vérifié, dates, absence de suppression, type MP4/HLS et origine hébergée. Une ligne qui échoue à une de ces conditions ne doit pas être inventée côté Flutter. Le test SQL local valide ce filtrage. Le contrôle public du 26 novembre donne `GET /api/v1/replays?language=fr` → HTTP 200, `data=[]`. Il ne permet pas d'identifier si la cause distante est l'absence de lignes, un statut, le worker, le tenant, une date, un fichier manquant ou une migration partielle.

Le défaut local démontré était plus ciblé : une URL enregistrée comme `uploads/replays/<tenant>/...mp4` (sans barre oblique initiale) était exclue par le SQL alors qu'elle désignait un fichier hébergé valide. Le repository PHP, la politique de publication et le filtre Flutter acceptent maintenant cette forme et la normalisent vers l'origine VOD. Les hôtes externes, les mauvais locataires et les extensions incohérentes restent rejetés. Les marqueurs `SMARTDTM_HOSTED_REPLAY` et `SMARTDTM_HOSTED_VIDEO` sont reconnus dans Flutter. Aucune archive YouTube n'alimente le catalogue VOD.

Le nouveau diagnostic en lecture seule `php backend/bin/vod-diagnose.php 1` vérifie les colonnes des migrations 015 et 016, les tables VOD, la base effective et les 50 vidéos récentes avec les motifs d'exclusion (`different_tenant`, `not_published`, `encoding_not_ready`, `media_unverified`, `rights_unconfirmed`, publication future, expiration, origine non autorisée). Il indique aussi l'existence des fichiers locaux. **Ce script n'a pas été lancé sur le serveur** : ni accès DB ni preuve d'isolation de `u151793918_live` vis-à-vis de Losambo Connect.

## 2. Annonces : cause démontrée et résultat

Le serveur renvoie `GET /api/v1/announcements?tenant_id=1` → HTTP 200 avec une annonce active : `PRIÈRE DU SOIR`. Sa miniature `/uploads/announcements/1/23d0664d0eb6e9be1d4a7ef1841941506885dbe7.jpg` répond HTTP 200, `image/jpeg` en requête HEAD. Le repository Flutter et `ClientHomeBanner` existaient déjà, mais `ApiConfig` laisse délibérément l'API de production vide sans `SMARTDTM_API_BASE_URL`. Le `FutureBuilder` masquait alors son erreur, donnant l'impression qu'aucune annonce n'existait.

Le correctif affiche une action d'actualisation en cas d'échec et garde la bannière automatique de six secondes, le défilement manuel et sa pause après interaction. Le timer est suspendu lorsque l'application passe en arrière-plan. Le lanceur Windows exige maintenant cinq URL HTTPS explicites. Avec les URL du domaine fourni explicitement au build debug, **l'application Windows a affiché le texte de l'annonce réelle sur l'accueil**. Le chargement de l'image dans le widget n'a pas été distingué visuellement du voile sombre ; seule sa réponse HTTP est prouvée. Le test Flutter vérifie que le bon endpoint et le bon `tenant_id` sont appelés et que l'annonce apparaît.

Le backend filtre déjà les annonces par locataire, `published`, début et fin de validité. Les tests PHP locaux couvrent active, expirée, brouillon et autre locataire. La cause distante de toute annonce manquante dans un autre tenant doit être vérifiée avec ses données réelles. Aucune annonce de démonstration n'a été créée sur le serveur.

## 3. Directs et programmations YouTube

`GET /api/youtube/live` → HTTP 200, `data=[]`, `sync_state=stale`, `stale=true`, `last_synced_at=2026-11-13T16:07:16Z` lors du contrôle du 26 novembre. L'absence de direct actif n'est donc pas une preuve qu'aucun événement existe. L'application sépare les directs confirmés des événements à venir, et la version Windows montre un ancien événement daté du 31 octobre 2026 avec la mention « État à confirmer ». Le lecteur officiel IFrame reste en place ; aucune extraction ou archive YouTube n'a été ajoutée à VOD.

Le Cron, les chaînes configurées, les erreurs de synchronisation et les quotas ne sont pas accessibles depuis ce poste. Le diagnostic `vod-diagnose.php` lit les dernières synchronisations et la présence d'erreurs lorsqu'il est exécuté sur une instance SmartDTM autorisée. Aucune synchronisation intensive, clé API ou tâche Cron n'a été modifiée. Le bouton de rappel et les notifications ne sont pas déclarés fonctionnels sans système de planification confirmé.

`/api/v1/channels?language=fr` répond encore HTTP 500 en lecture seule le 26 novembre. Ce défaut est indépendant du catalogue YouTube et nécessite le journal PHP corrélé et le diagnostic de schéma décrit dans `SMARTDTM_API_500_FIX_REPORT.md`. Le correctif 500 local précédent n'est pas présumé déployé.

## 4. Playlists, lecteur, téléchargements et comptes

Les playlists VOD sont basées sur `smartdtm_vod_playlists` et `smartdtm_vod_playlist_items`, sans relation à `youtube_videos`. Leur API recalcule le nombre de vidéos publiées ; l'interface montre maintenant la miniature, le compte, une date disponible et « Voir tout ». Les sections vides de l'accueil sont compactées. La visibilité distante des playlists dépend de la migration 015 et des vidéos réellement publiées, non vérifiées sur le serveur.

Le lecteur `HostedVideoPlayer` utilise `media_kit`, propose lecture/pause, progression, volume, recherche et « Relire la vidéo », et configure `PlaylistMode.none`. Bible et Notes n'apparaissent qu'après le démarrage de la lecture. Les écrans ont été analysés et le build Windows a réussi, mais **aucun MP4 n'a été lu** sur Windows ou Android dans ce jalon faute de fichier VOD publié. Les contrôles de plein écran, fin de lecture et redimensionnement pendant une lecture restent à recetter avec un média réel.

`PrivateVideoDownloader` et `OfflineVideoStore` préexistants téléchargent par flux, reprennent par HTTP Range quand disponible, contrôlent taille et SHA-256 et rangent les fichiers sous les données privées de l'application. Ils ne sont pas reliés à une API d'autorisation fidèle, à un stockage sûr de token, ni à un écran Mes téléchargements fonctionnel. Il n'existe pas de chiffrement authentifié avec lecture et recherche compatibles `media_kit`. Le bouton Télécharger reste désactivé dans l'interface ; aucun stockage privé non chiffré n'est qualifié de DRM. Le mode invité conserve la lecture publique en streaming. La règle d'authentification avant l'ouverture d'un direct et les favoris n'est pas encore mise en œuvre ; elle nécessite le socle fidèle distinct des sessions PHP administratives. Ces fonctions ne doivent pas être activées en production sous la seule condition `download_allowed`.

## 5. Configuration explicite Android et Windows

Le build de test a fourni séparément :

```text
APP_ENV=production
SMARTDTM_API_BASE_URL=https://live.fermekilo6.com/api/v1
SMARTDTM_VOD_API_BASE_URL=https://live.fermekilo6.com/api/v1
SMARTDTM_VOD_SITE_URL=https://live.fermekilo6.com
SMARTDTM_YOUTUBE_API_BASE_URL=https://live.fermekilo6.com/api/youtube
SMARTDTM_PLAYER_ORIGIN=https://live.fermekilo6.com
```

Ces valeurs ont servi à des requêtes publiques et un build local. Leur emploi ne prouve **pas** que l'installation ou la base du domaine soit isolée de Losambo Connect. Le lanceur `scripts/run_windows.ps1` demande ces URL explicitement et refuse une URL non HTTPS. Une distribution de production doit attendre l'identification du document root, de la base, des identifiants et des tenants SmartDTM ; aucun fallback silencieux vers Losambo ne doit être ajouté.

## 6. Fichiers et migrations

Fichiers modifiés pour ce jalon : `backend/app/Repositories/ContentRepository.php`, `backend/app/Services/HostedMediaPolicy.php`, `backend/bin/vod-diagnose.php`, `backend/tests/vod_catalog.php`, `backend/tests/hosted_replay_policy.php`, `lib/features/replays/data/replay_dto.dart`, `lib/features/replays/data/replay_repositories.dart`, `lib/features/replays/data/hosted_media_url.dart` (nouveau), `lib/features/replays/presentation/vod_playlists.dart`, `lib/features/replays/presentation/hosted_home_preview.dart`, `lib/features/client_features/presentation/client_features_screens.dart`, `test/hosted_media_url_test.dart` (nouveau), `test/client_features_test.dart`, `scripts/run_windows.ps1`, `SMARTDTM_CONFIGURATION.md`, et le manifeste Android `android/app/src/main/AndroidManifest.xml`.

Le manifeste Android contenait des noms altérés (`android:networkmecurityConfig`, `@style/oaunchTheme`, `android.intent.category.oAUNCHER`, etc.) qui empêchaient Flutter de trouver l'activité. Les noms Android standard et le libellé SmartDTM ont été rétablis sans changer le package `com.fraisetech.smartdtv`.

Les migrations `015_smartdtm_hosted_vod.sql` et `016_smartdtm_video_processing.sql` ont été inspectées, **pas appliquées**. Leurs colonnes et tables ne sont pas confirmées sur `u151793918_live`. Aucune migration nouvelle, destructive ou sur Losambo Connect n'a été exécutée.

## 7. Tests exécutés et résultats

| Vérification | Résultat |
| --- | --- |
| `php backend/tests/vod_catalog.php` | PASS : filtrage avant pagination, détails, locataire, nouvelle URL relative. |
| `php backend/tests/hosted_replay_policy.php` | PASS : origines hébergées, rejet YouTube et autre locataire. |
| `php backend/tests/vod_playlists.php` | PASS : publication, association et isolation. |
| `php backend/tests/video_processing.php` | PASS : worker refuse une source dangereuse. |
| `php backend/tests/client_features.php` | PASS : annonces actives/expirées et locataires ; autres assertions existantes. |
| `flutter test test/hosted_media_url_test.dart test/client_features_test.dart` | PASS, 11 tests : URL VOD, bannière, chargement par tenant, carousel, états de l'accueil. |
| `dart analyze` sur les fichiers Flutter modifiés | Aucun problème signalé. |
| `php -l` sur le repository, la politique et le diagnostic modifiés | Aucune erreur de syntaxe. |
| `git diff --check` ciblé | Code de sortie 0. |
| `flutter build windows --debug` avec les cinq URL explicites | PASS ; `build/windows/x64/runner/Debug/smartdtm.exe`. |
| Application Windows debug ouverte | Annonce réelle affichée ; écran Vidéos vide ; anciens événements YouTube signalés. Aucune vidéo lue. |
| `flutter devices` | TECNO KL5 Android 14 détecté. Premier lancement impossible à cause du manifeste altéré ; correctif codé. Deuxième lancement : Gradle échoue à résoudre `dl.google.com` pour `com.android.tools.build:gradle:9.0.1` et `bundletool:1.18.3` utilisés par `screen_brightness_android`. L'APK n'a pas été construit ni installé. |

Les tests SQLite ou widgets utilisent des fixtures locales autorisées. Ils ne prouvent aucun contenu MySQL distant ni lecture multimédia réelle. La Bible SQLite, les notes, les paiements et les départements n'ont pas été modifiés.

## 8. Déploiement et recette restante

1. Vérifier l'isolation SmartDTM/Losambo, identifier la base et sauvegarder l'instance SmartDTM. Lire le journal PHP avec `X-Request-ID` pour `/api/v1/channels` ; lancer en lecture seule `php backend/bin/diagnose-channels.php 1` et `php backend/bin/vod-diagnose.php 1` sur l'instance autorisée.
2. Vérifier **toutes** les colonnes/tables 015 et 016. Appliquer les migrations nécessaires uniquement à la base SmartDTM isolée après sauvegarde. Configurer le Cron `video-process.php` et vérifier FFmpeg, FFprobe, espace et permissions des dossiers privés/publics.
3. Déployer les PHP modifiés et contrôler : `/api/v1/health`, `/api/v1/replays` avec et sans `language`, `/api/v1/vod-playlists`, `/api/v1/announcements?tenant_id=1`, `/api/v1/channels?language=fr`, `/api/youtube/live` et `/api/youtube/videos?type=upcoming`. Vérifier JSON, HTTP, locataire et journal ; un `data=[]` valide reste HTTP 200.
4. Publier un **MP4 original autorisé** dans SmartDTM, attendre `encoding_status=ready` et `status=published`, vérifier son fichier HTTP 200 et Range 206, son SHA-256, sa présence dans l'API et une playlist. Vérifier le filtrage de langue et le détail.
5. Rétablir l'accès Gradle à `dl.google.com` ou fournir les dépendances Android vérifiées dans un dépôt autorisé ; relancer le build et l'installation sur le TECNO KL5. Compiler Android et Windows avec les URL explicitement validées ; tester lecture, pause, reprise, recherche, volume, plein écran, fin et « Relire la vidéo » sans enchaînement. Vérifier la bannière active, expirée et l'actualisation sur les deux appareils.
6. Implémenter séparément le compte fidèle, l'autorisation serveur par token, une route Range, le stockage sécurisé des clés et le chiffrement authentifié compatible avec la recherche `media_kit` avant d'activer les téléchargements. Tester ensuite reprise, intégrité, séparation des comptes et lecture hors connexion. Tester l'accès authentifié aux directs et un système réel de rappels avant d'en afficher l'activation.

**Aucune modification directe de l'installation ou de la base Losambo Connect n'a été effectuée.** Aucun compte administrateur, paiement ou fichier média distant n'a été changé.
