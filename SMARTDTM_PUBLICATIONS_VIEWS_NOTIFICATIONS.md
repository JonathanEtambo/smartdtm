# Publications My DTM, vues et notifications

## Réalisé dans le dépôt

- L'accueil Flutter présente My DTM dans un panneau dédié avec accès direct au profil. Les pensées publiées sont déjà affichées sous ce panneau. Elles sont maintenant rechargées lors des actualisations de l'accueil ; une nouvelle pensée déclenche un message dans l'application **si elle est ouverte sur l'accueil**.
- Le démarrage effectif du lecteur enregistre une vue SmartDTM pour une rediffusion hébergée ou un direct YouTube officiel regardé dans l'application. Les pages Web des rediffusions enregistrent aussi une vue au démarrage. Les tentatives répétées avec le même identifiant d'événement ne rajoutent pas de vue. L'API contrôle l'église et la publication du média, et limite le débit des requêtes.
- Le nombre de vues est exposé dans les réponses des rediffusions et des directs, puis affiché dans le détail vidéo, les playlists, le lecteur de direct, les pages Web des rediffusions et le suivi administratif d'une vidéo. Il s'agit des **démarrages de lecture dans SmartDTM**, pas des vues globales YouTube ni des spectateurs simultanés.

## Migration préparée

`backend/database/migrations/022_smartdtm_media_views.sql` ajoute `replays.view_count`, `youtube_videos.smartdtm_view_count` et une table d'événements idempotents. Elle doit être appliquée **uniquement** sur la base SmartDTM, après la migration 021 et avant le nouveau code PHP. Aucun compteur historique n'est inventé : les valeurs commencent à zéro.

## Notifications téléphone : configuration manquante

L'utilisateur a confirmé qu'aucun projet Firebase SmartDTM n'existe encore. Le message dans l'application ouverte fonctionne avec l'actualisation de l'accueil. **Aucune notification push en arrière-plan ou application fermée n'a été codée ni validée.** Pour cette étape, il faut créer le projet Firebase, enregistrer l'application Android sous `com.fraisetech.smartdtv`, configurer FlutterFire et Firebase Cloud Messaging, obtenir l'autorisation de notification sur l'appareil, puis mettre en place l'enregistrement des appareils et l'envoi côté serveur après publication. Ne pas placer de clé de service Firebase dans Flutter ou dans le dépôt. Documentation officielle : https://firebase.google.com/docs/flutter/setup et https://firebase.google.com/docs/cloud-messaging/flutter/get-started .

## Vérifications locales

- `php backend/tests/media_views.php` : compteur, déduplication, église et publication OK.
- `php backend/tests/vod_catalog.php`, `vod_playlists.php`, `secure_catalog.php`, `api_500_routes.php`, `public_home.php`, `share_video_view.php`, `public_media_views.php` : OK.
- Syntaxe PHP des fichiers modifiés et `node --check backend/public/assets/share_video.js` : OK.
- Analyse Dart des fichiers modifiés : aucune anomalie.
- `flutter test --no-pub test/client_features_test.dart test/youtube_test.dart test/replay_detail_design_test.dart` : 35 tests réussis.
- `flutter test --no-pub test/hosted_media_url_test.dart` : 7 tests réussis.
- `php backend/tests/run.php` : 17 tests, 1 échec dans `pending external channel fields validate`, sans rapport démontré avec les vues.

## Déploiement et recette

1. Sauvegarder la base SmartDTM et vérifier la présence des migrations précédentes, puis appliquer la migration 022 sur **cette base seulement**. Ne pas toucher Losambo Connect.
2. Déployer le backend et les ressources publiques modifiés ensemble. Reconstruire les applications Android et Windows avec les URL SmartDTM de production déjà utilisées.
3. Vérifier une rediffusion réellement publiée : lecture sur Web et Android, puis `view_count` croissant dans `/api/v1/replays` et `/api/v1/replays/{id}`. Répéter le même événement POST pour vérifier qu'il n'ajoute pas une seconde vue.
4. Pendant un direct YouTube confirmé, vérifier la lecture Android et `smartdtm_view_count` dans `/api/youtube/live` ; le compteur du direct se met à jour après le premier événement de progression du lecteur.
5. Publier une pensée autorisée, actualiser l'accueil ouvert et vérifier le message et la carte. Tester la mise en page sur téléphone et Windows.

Aucune route de production, migration MySQL Hostinger, réception de push, lecture Android réelle ou direct réel n'a été vérifié dans cette session. Les lectures hors connexion ne sont pas comptées immédiatement. Le lecteur YouTube intégré au site Web ne remonte pas encore ses démarrages ; son compteur SmartDTM reflète les lectures dans l'application.
