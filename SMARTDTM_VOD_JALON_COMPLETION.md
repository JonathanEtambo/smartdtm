# SmartDTM — état du jalon VOD et du lancement Windows

Date de vérification : 25 novembre 2026. **Jalon VOD non terminé.** Aucune migration ni modification n'a été exécutée sur le serveur de production.

## 1. Problèmes initiaux

- L'accueil distant et `/api/v1/replays` sans paramètre renvoyaient HTTP 500.
- La liste VOD était filtrée après pagination côté application ; des pages pouvaient paraître vides alors que des vidéos valides suivaient.
- La seule rediffusion actuellement exposée par l'API pointe vers un MP4 qui répond HTTP 404.
- Les playlists YouTube ne peuvent pas servir de catalogue de vidéos originales hébergées.
- L'indicateur YouTube indiquait `sync_state=stale` avec `meta.stale=false`.
- `flutter run -d windows` échouait immédiatement sur `hmake_minimum_required` dans `windows/CMakeLists.txt`. Le fichier `windows/runner/main.cpp` contenait aussi des symboles C++ altérés.

## 2. Causes prouvées et limites du diagnostic

- Le 500 de `/api/v1/replays` sans `language` révèle un avertissement PHP `Undefined array key "language"` dans `public/index.php:82` et `ContentRepository.php:22` sur le serveur. `/api/v1/replays?language=fr` répond 200. Le code déployé diffère de la copie locale, qui prévoit déjà une valeur par défaut dans ces chemins.
- `/api/v1/health` répond 200 avec `database=true` : la connexion générale à la base fonctionne. Cela ne prouve ni le schéma de toutes les tables ni les droits de tous les comptes ou fichiers.
- La cause du 500 de `/` et de `/api/v1/channels` reste inconnue sans journaux serveur. Un lien avec la liste des chaînes est une hypothèse, pas un diagnostic confirmé.
- Le MP4 de la rediffusion 1 répond 404 tant à `HEAD` qu'à une requête avec `Range: bytes=0-1023`. Il n'est donc pas lisible depuis cette URL lors du contrôle.
- Le `CMakeLists.txt` local comportait de nombreuses substitutions de lettres dans les commandes et chemins. Le code C++ du point d'entrée Windows était également invalide.

## 3. Corrections réellement codées

- SQL VOD : vérification du statut, des droits, du média, des dates et du domaine/chemin autorisé avant `LIMIT/OFFSET` ; recherche `q` dans cette même requête. Le détail respecte maintenant aussi les dates de publication et de disponibilité.
- Politique média : MP4/HLS original hébergé sur le site configuré ou dans le répertoire d'upload du locataire ; disponibilité vérifiée avant publication. Une archive YouTube ne sert jamais de substitution.
- Administration existante étendue : téléversement ou URL, titre, description, miniature, date, statut, playlist, droits confirmés et téléchargement autorisé. La modification générique empêche de changer silencieusement la source d'un replay et de publier un média non vérifié.
- Playlists VOD distinctes : tables et API dédiées, édition administrative, ordre et associations isolées par locataire. Affichage dans l'accueil et le menu Vidéo.
- Lecteur SmartDTM `media_kit` pour MP4/HLS sur Android et Windows, avec pause, reprise, progression, volume, plein écran et bouton « Relire la vidéo » à la fin. La liste de lecture ne lance pas automatiquement un autre titre. Le lecteur YouTube reste réservé aux directs.
- Santé YouTube : `meta.stale` est vrai quand l'état de synchronisation signale une ancienne synchronisation.
- Windows : restauration des commandes CMake et des identifiants C++ valides ; nom de fenêtre et d'exécutable SmartDTM.
- Identité visuelle : l'image fournie est copiée dans deux nouveaux assets SmartDTM, branchée sur le logo de l'interface et utilisée pour générer les icônes Android, iOS, Web et Windows. Les fichiers originaux Losambo restent présents.

## 4. Fichiers modifiés ou créés pour ce jalon

- Backend : `backend/app/Repositories/ContentRepository.php`, `backend/app/Repositories/VodPlaylistRepository.php`, `backend/app/Services/HostedMediaPolicy.php`, `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Controllers/Admin/VodPlaylistController.php`, `backend/app/Controllers/Admin/CrudController.php`, `backend/app/Controllers/YouTubeApiController.php`, `backend/app/Views/admin/replays/form.php`, `backend/app/Views/admin/replays/playlists.php`, `backend/public/index.php`, `backend/config/config.php`, `backend/.env.example`, `backend/bin/vod-diagnose.php`.
- Flutter : `lib/features/replays/data/replay_repositories.dart`, `lib/features/replays/presentation/hosted_video_player.dart`, `lib/features/replays/presentation/vod_playlists.dart`, `lib/features/replays/presentation/hosted_home_preview.dart`, `lib/features/home/presentation/screens.dart`, `pubspec.yaml`, `pubspec.lock`.
- Windows et logo : `windows/CMakeLists.txt`, `windows/runner/main.cpp`, `windows/runner/resources/app_icon.ico`, `lib/core/constants/app_assets.dart`, `assets/branding/logo/smartdtm_logo.png`, `assets/branding/icon/smartdtm_icon.png`, ressources d'icône générées sous `android/app/src/main/res`, `ios/Runner/Assets.xcassets/AppIcon.appiconset` et `web`.
- Tests : `backend/tests/hosted_replay_policy.php`, `backend/tests/vod_catalog.php`, `backend/tests/vod_playlists.php`.

## 5. Migration préparée

`backend/database/migrations/015_smartdtm_hosted_vod.sql` ajoute les métadonnées de vérification/droits/téléchargement aux rediffusions et crée `smartdtm_vod_playlists` ainsi que `smartdtm_vod_playlist_items`. Elle est additive, indépendante des relations `youtube_videos`, et **n'a pas été appliquée à la production**. Valider la sauvegarde, le schéma et les index sur un environnement SmartDTM autorisé avant l'exécution.

## 6. Tests exécutés

- `php backend/tests/hosted_replay_policy.php` : PASS.
- `php backend/tests/vod_catalog.php` : PASS (filtrage SQL avant pagination, locataire et détail).
- `php backend/tests/vod_playlists.php` : PASS (publication, association, isolation du locataire).
- `php backend/tests/client_features.php` : PASS.
- `php -l backend/app/Repositories/ContentRepository.php` : aucune erreur de syntaxe.
- `flutter pub get` : succès. `dart run flutter_launcher_icons` : icônes Android, iOS, Web et Windows générées.
- `flutter test --no-pub` : 124 tests réussis après les changements de logo, de lecteur et de catalogue.
- `dart analyze` sur les six fichiers Dart modifiés : aucune anomalie.
- `flutter build windows --debug --no-pub` : succès, `build/windows/x64/runner/Debug/smartdtm.exe` produit. Le premier essai a échoué faute de NuGet, le second à cause d'un cache CMake local visant `C:\Program Files\Project` ; le CLI NuGet signé fourni par le script du dépôt et la remise à zéro de `CMAKE_INSTALL_PREFIX` ont permis le troisième essai.
- L'exécutable Windows a été démarré le 25 novembre 2026 : son processus restait actif après cinq secondes. Cela confirme le démarrage du processus, sans valider encore l'interface ou la lecture vidéo.
- `flutter run -d windows --no-pub` : succès après fermeture de cette première instance (elle verrouillait l'exécutable pendant la recompilation). Le processus SmartDTM démarre, FFmpeg et `media_kit_libs_windows_video` se chargent, et le service de débogage Dart est disponible. Aucun MP4 n'a été lu durant cette vérification.

## 7. Routes HTTP réellement vérifiées

Contrôles en lecture seule sur `https://live.fermekilo6.com` ; aucun déploiement effectué :

| Route | Réponse constatée |
| --- | --- |
| `/` | 500, page « Service temporairement indisponible » |
| `/api/v1/health` | 200, `database=true` |
| `/api/v1/replays` | 500, avertissement PHP sur `language` |
| `/api/v1/replays?language=fr` et `?language=en` | 200, une rediffusion publiée, ID 1 |
| `/api/v1/replays/1` | 200 |
| MP4 déclaré pour la rediffusion 1 | 404 sur `HEAD` et `Range` |
| `/api/v1/categories?language=fr` | 200 |
| `/api/v1/channels` | 500 |
| `/api/youtube/live` | 200, données vides, état `stale`, dernière synchronisation le 13 novembre 2026 à 16:07:16 UTC, mais `meta.stale=false` sur le serveur actuel |

Les nouvelles routes `/api/v1/vod-playlists` n'ont pas été vérifiées sur un serveur déployé.

## 8. Vidéos réellement lues

**Aucune.** La seule URL MP4 distante connue répond 404 ; aucun MP4 original autorisé n'a été fourni ou publié sur un environnement SmartDTM de test. Aucun appareil Android n'est connecté. Une compilation Windows, même réussie, ne constitue pas un test de lecture.

## 9. Limitations restantes

- Critère principal non satisfait : pas de MP4 original publié, récupéré par l'API, affiché et lu sur Android et Windows.
- Les journaux PHP, le schéma réel et les permissions du serveur ne sont pas accessibles ici ; les 500 de l'accueil et des chaînes restent à diagnostiquer sur place.
- Le backend déployé et les migrations diffèrent du code local. Les corrections locales ne réparent pas la production avant déploiement contrôlé.
- Le chemin local vérifie l'existence du fichier, mais une recette HTTP 200/206 avec `Content-Type` et `Range` reste obligatoire après déploiement.
- L'édition avancée d'une rediffusion existante (texte traduit, droits et rattachement à une playlist) doit être validée dans le formulaire administratif existant ; la création et les playlists ont été étendues.
- La configuration VOD Flutter exige `SMARTDTM_VOD_API_BASE_URL`/`VodConfig.apiBaseUrl` adaptée au serveur cible. Aucun serveur en erreur n'a été activé par défaut.
- Pas de validation de lecture native Android, Windows ni du redimensionnement Windows dans ce contrôle.

## 10. Déploiement et recette sur un environnement SmartDTM autorisé

1. Sauvegarder la base et les fichiers SmartDTM de l'environnement cible. Comparer le code PHP effectivement déployé avec ce dépôt, spécialement `public/index.php:82` et `ContentRepository.php:22` ; lire les journaux PHP/web des requêtes 500, la trace d'exception et les permissions des répertoires `public/uploads/replays`.
2. Exécuter en lecture seule `php backend/bin/vod-diagnose.php` avec l'environnement de test configuré. Contrôler PDO, version PHP/extensions, existence des tables et colonnes VOD, droits de lecture du MP4, espace disque, Cron YouTube, date de dernière tentative et erreur de synchronisation. Ne pas modifier les clés API ni déclencher de synchronisation intensive.
3. Appliquer la migration 015 uniquement à la base de test SmartDTM après revue. Configurer `SMARTDTM_VOD_SITE_URL`, les variables de base et l'URL API Flutter pour ce test.
4. Fournir un MP4 original ou un MP4 de démonstration aux droits confirmés. Publier par l'administration SmartDTM avec titre, description, date, miniature, playlist et politique de téléchargement. Vérifier que les requêtes `HEAD` et `Range` au fichier répondent 200/206, MIME `video/mp4`, puis que `/api/v1/replays?language=fr`, `/api/v1/replays/{id}` et les playlists renvoient ce même média.
5. Sur Windows et Android, vérifier lecture, pause, reprise, progression, volume, plein écran, fin, « Relire la vidéo », absence d'enchaînement automatique et redimensionnement Windows. Consigner plateforme, source MP4, URL et résultats exacts. Faire ensuite une nouvelle vérification HTTP de l'accueil, des chaînes, des replays et de la santé YouTube.

Le jalon ne doit être déclaré terminé qu'après ces preuves sur les deux plateformes.
