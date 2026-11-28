# SmartDTM — rediffusions et accueil Flutter

27 novembre 2026. **Correctifs locaux validés ; publication de bout en bout non vérifiée sur Hostinger.**

## Problème constaté et corrections

- Le formulaire Web demandait des réglages sans utilité pour l'envoi simple. Sans champ `status`, le contrôleur aurait enregistré un nouvel upload en brouillon. Le formulaire demande maintenant fichier, titre, description facultative, miniature facultative, playlist publiée facultative et confirmation des droits. Pour un original, le contrôleur demande automatiquement `published` après traitement. La page de suivi montre « En préparation », « Publiée » ou « Échec » et s'actualise toutes les huit secondes tant qu'un traitement est en cours.
- Le worker existant copie déjà un MP4 H.264/AAC validé par FFprobe sans réencodage ; les autres fichiers passent par FFmpeg. Ce code n'a pas été modifié. Il dépend toujours du Cron, des binaires, de l'original privé et du schéma 018. **La cause des vidéos de production bloquées et du `data=[]` n'est pas prouvée sans leurs lignes MySQL, fichiers et journaux serveur.** Aucun statut n'a été forcé.
- L'accueil assemblait ses sections après plusieurs appels YouTube groupés. Les appels directs et directs programmés tolèrent désormais une panne séparément ; annonces, église, programmes, rediffusions et playlists ont leur propre chargement. Le catalogue VOD et les playlists sont rafraîchis au retour sur l'accueil, à l'ouverture de Vidéos, à la reprise de l'application et par action de l'utilisateur. Le repository parcourt les pages au-delà de l'ancienne limite de dix et signale une limite anormale au lieu de tronquer silencieusement. YouTube reste réservé aux directs et programmes prévus.
- Les cartes Vidéos et accueil affichent les miniatures réelles. Les erreurs réseau/API restent distinctes d'une liste réellement vide. Les URL média demeurent limitées à l'origine VOD SmartDTM et au locataire de la vidéo.

## Accueil et annonces

Ordre : en-tête avec logo et bienvenue, informations de l'église, annonces, prochain programme réel, directs confirmés, dernières rediffusions, playlists VOD, accès rapides. La largeur de lecture est plafonnée ; les cartes passent de trois à deux puis une colonne selon la fenêtre. La bannière est plus haute sur grand écran et conserve la lisibilité sur téléphone.

Le carousel utilise les annonces publiées de l'API. Il dispose d'un dégradé, d'un texte d'action visible, d'indicateurs animés, de flèches et du glissement tactile ou à la souris. Il avance toutes les six secondes seulement s'il existe plusieurs annonces et si l'accueil est actif et visible. L'interaction manuelle suspend deux cycles ; les préférences d'animations réduites et l'arrière-plan sont respectés. Les images voisines sont préchargées une fois et les contrôleurs/timers sont libérés.

## Fichiers modifiés pendant ce jalon

`backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/form.php`, `backend/app/Views/admin/replays/preview.php`, `lib/features/youtube/presentation/youtube_catalog_screen.dart`, `lib/features/client_features/presentation/client_features_screens.dart`, `lib/features/replays/presentation/hosted_home_preview.dart`, `lib/features/replays/data/replay_repositories.dart`, `lib/features/home/presentation/screens.dart`, `pubspec.yaml`, `pubspec.lock`, `test/client_features_test.dart`, `test/hosted_media_url_test.dart` et ce rapport. Les modifications Git préexistantes ont été conservées. Aucune nouvelle migration ni modification de Losambo Connect, Bible, notes, dons, comptes ou package Android.

`flutter_native_splash` a été déplacé de dépendance de développement à dépendance directe : le build Android Release échouait à compiler le registrant généré qui instancie `FlutterNativeSplashPlugin`. Les métadonnées ont été régénérées hors ligne ; le plugin y est désormais marqué comme dépendance directe.

## Tests réellement exécutés

- PHP : `video_processing.php`, `vod_catalog.php`, `vod_playlists.php`, `api_500_routes.php` : réussis. Syntaxe des trois fichiers PHP modifiés : valide.
- Flutter : `client_features_test.dart`, `hosted_media_url_test.dart`, `youtube_test.dart` : 29 tests réussis. Ils couvrent notamment le carousel actif/inactif, le retour sur l'accueil, l'indépendance des services, la pagination au-delà de dix pages, la vérification des URL hébergées et le réarrangement des cartes lors d'un redimensionnement.
- Analyse Dart ciblée : aucune anomalie.
- Windows Release avec les cinq URL `https://live.fermekilo6.com` : `build/windows/x64/runner/Release/smartdtm.exe` généré après les derniers changements.
- Android Release avec les cinq mêmes URL : `build/app/outputs/flutter-apk/app-release.apk` généré après les derniers changements (342,2 Mo). Le premier essai avait échoué sur le plugin Splash ; les essais après correction ont réussi, dont le dernier en 153,0 s.

## Hostinger et limitations

Avant tout déploiement, confirmer que le domaine pointe vers **la base SmartDTM isolée**, la valeur réelle de `SMARTDTM_CHURCH_TENANT_ID`, les colonnes de 018, l'état des vidéos 1–4, leurs originaux, les droits, la commande et le journal Cron, `proc_open`, FFprobe et FFmpeg. Si 018 manque sur cette base vérifiée, appliquer uniquement la migration additive selon la procédure de déploiement, puis déployer ensemble le contrôleur et le worker correspondants. Ne pas migrer la base Losambo Connect.

Après déploiement, publier un MP4 original autorisé depuis le formulaire, attendre `ready` puis `published`, contrôler `GET /api/v1/replays?language=fr`, l'URL HTTPS et la playlist, puis rafraîchir et lire sur Windows et Android. Vérifier aussi les annonces et le redimensionnement Windows avec des données réelles. Les requêtes locales vers `/api/v1/health`, `/api/v1/replays?language=fr`, `/api/v1/announcements` et `/api/v1/vod-playlists` ont toutes échoué avant HTTP avec « Hôte inconnu » ; **aucune vidéo ni annonce de production n'a été consultée ou lue ici**. Les builds ne prouvent pas cette recette. L'APK Release du dépôt utilise encore la signature de débogage prévue par `android/app/build.gradle.kts` ; ne pas le distribuer comme version publique signée.
