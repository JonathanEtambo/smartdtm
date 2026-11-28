# SmartDTM — sources vidéo et comptes fidèles

Date : 23 novembre 2026. Ce rapport décrit le code de la copie SmartDTM. Aucun déploiement, migration ou changement de données Losambo Connect n'a été effectué.

## Audit initial et vérification du site

- L'accueil Flutter récupérait `/api/youtube/videos` pour les « dernières vidéos » et affichait les playlists existantes, dont les éléments sont liés à `youtube_videos`. Le menu Vidéo et la section Rediffusions utilisaient également le catalogue YouTube.
- Le menu Direct utilisait `/api/youtube/live`. Le lecteur YouTube existant emploie l'IFrame officiel dans une WebView Android et une WebView Windows.
- Le backend copié expose `/api/v1/replays`, `/api/v1/replays/{id}` et une administration des rediffusions avec formulaire MP4 ou URL HTTPS. Les tables de playlists de `013_client_features.sql` référencent YouTube, donc elles ne constituent pas des playlists de médias hébergés.
- Le lecteur de rediffusion existant emploie `video_player` avec un contrôle de type HLS pour les directs. Le projet ne contient pas de backend Windows déclaré pour `video_player`; la lecture MP4/HLS Windows n'est donc pas certifiée.
- Vérification HTTP en lecture seule le 23 novembre 2026 : `https://live.fermekilo6.com/` et `/api/v1/replays` ont répondu **500**. `/api/youtube/live` a répondu **200** avec `data: []` et un `last_synced_at` au 13 novembre 2026. Aucun fichier MP4/HLS original, catalogue VOD exploitable, miniature, catégorie, interface de publication du site en service, support Range/206, MIME, codecs, capacité de bande passante ou droits de téléchargement n'a pu être confirmé. Les routes citées sont celles du dépôt copié, pas une preuve de déploiement sur le domaine.

## Modifications effectuées dans cette copie

- `lib/core/config/environment.dart` introduit `SMARTDTM_VOD_SITE_URL` (défaut `https://live.fermekilo6.com`) et `SMARTDTM_VOD_API_BASE_URL` (vide tant que l'API réelle n'est pas disponible). `SMARTDTM_API_BASE_URL` reste indépendant.
- `lib/features/replays/presentation/replay_providers.dart` utilise la configuration VOD pour les rediffusions. Aucune URL API VOD n'est supposée sous le domaine connu.
- `lib/features/replays/data/replay_repositories.dart` n'admet dans le catalogue REST que les réponses déclarées `SMARTDTM_HOSTED_REPLAY`, avec MP4/HLS HTTPS dont l'hôte est celui du site VOD. Les URL YouTube, les chemins d'autres hôtes et les types non reconnus sont écartés, y compris à la consultation d'un détail. Le cache VOD antérieur n'est plus chargé par défaut pour éviter d'afficher d'anciens éléments non vérifiés.
- `lib/features/home/presentation/screens.dart` relie le menu Vidéo au catalogue des rediffusions hébergées. `lib/features/replays/presentation/hosted_home_preview.dart` affiche un aperçu limité de ce catalogue ou un état vide/indisponible.
- `lib/features/youtube/presentation/youtube_catalog_screen.dart` retire les vidéos YouTube ordinaires et les playlists YouTube de l'accueil. Le menu Direct affiche les directs confirmés, les diffusions programmées et un accès distinct aux rediffusions hébergées. L'ancienne entrée YouTube Rediffusions délègue à l'écran hébergé.
- `lib/features/youtube/data/youtube_repository.dart` refuse l'ouverture d'un détail YouTube si son statut n'est plus `live` ou `upcoming`, ou s'il est périmé. Aucun direct terminé n'est versé automatiquement dans le catalogue hébergé.
- Les boutons et le filtre de favoris locaux ont été retirés du catalogue VOD public tant qu'une session fidèle et des favoris serveur ne sont pas disponibles.
- `backend/app/Repositories/ContentRepository.php` et la route effective dans `backend/public/index.php` limitent la liste et les détails publics des rediffusions aux MP4/HLS publiés du site configuré ou aux fichiers locaux `/uploads/replays/`. Le détail n'expose plus une rediffusion non publiée ou supprimée. La réponse indique `source_type: SMARTDTM_HOSTED_REPLAY` et `download_allowed: false` tant qu'un dispositif de droits et d'autorisation n'existe pas.

Cette séparation est appliquée dans l'interface et dans le catalogue REST copié. Elle ne signifie pas que des vidéos originales existent déjà sur le site. La pagination actuelle de `/api/v1/replays` filtre après la requête SQL; une future API de catalogue dédiée doit filtrer avant pagination.

## Playlists, lecteur et expérience vidéo

Les playlists de `013_client_features.sql` restent liées à `youtube_videos` et ne sont plus présentées comme playlists VOD SmartDTM. Aucune playlist hébergée n'a été inventée. Une future migration additive doit créer des collections liées aux identifiants des rediffusions hébergées, avec publication et nombre d'éléments, sans détourner les collections YouTube existantes.

Le lecteur MP4/HLS existant et l'écran de détail des rediffusions restent en place. Le parcours demandé (titre, miniature, partage, téléchargement autorisé, favori connecté, Bible et Notes seulement après démarrage, écran « Relire la vidéo ») n'est pas terminé. En particulier, aucun test réel Android/Windows n'a confirmé la lecture, les contrôles, le plein écran ou la fin de lecture. Le lecteur YouTube IFrame existant n'a pas été remplacé.

## Comptes fidèles, My DTM, favoris, notes et téléchargements

Les comptes fidèles SmartDTM, leurs sessions, la protection des directs, My DTM et les favoris synchronisés ne sont pas implémentés dans ce jalon. Le mode invité est préservé. Les favoris locaux existants restent dans le stockage de l'application mais ne sont plus exposés dans le catalogue VOD public; ils ne doivent pas être présentés comme des favoris protégés ou persistants après reconnexion. Les notes SQLite sont conservées sans migration MySQL, mais leur isolation entre plusieurs comptes sur un appareil reste à réaliser. Aucun fichier YouTube n'est extrait.

Le téléchargement n'est pas activé : l'API répond `download_allowed: false`. Avant activation, il faut établir les droits pour chaque fichier original, un endpoint de téléchargement authentifié avec contrôle d'accès, les parcours Android MediaStore et Windows Téléchargements, la progression, l'annulation, la vérification et les doublons. Une URL MP4 publique restera accessible hors application et ne constitue pas une protection DRM.

## Configuration et déploiement nécessaires

1. Réparer le HTTP 500 et identifier sur `live.fermekilo6.com` de vrais fichiers originaux MP4/HLS et leur droit de diffusion. Tester les URL, Range/206, MIME, segments HLS, codecs et débit sur Android et Windows.
2. Déployer séparément une instance/API SmartDTM autorisée. Configurer `SMARTDTM_VOD_API_BASE_URL` vers sa vraie route `/api/v1` et `SMARTDTM_VOD_SITE_URL` vers l'origine média vérifiée. Ne pas réutiliser automatiquement la base de comptes ni les sessions administrateur Losambo Connect. Configurer indépendamment `SMARTDTM_API_BASE_URL` et `SMARTDTM_YOUTUBE_API_BASE_URL`.
3. Examiner `013_client_features.sql` et `014_smartdtm_prayer_choices.sql` avec la base cible et une sauvegarde avant toute migration. Préparer des migrations additives pour playlists hébergées, droits de téléchargement, comptes fidèles et favoris. Aucune migration n'a été exécutée ici.
4. Ajouter une solution de lecture Windows réellement compatible MP4/HLS, puis vérifier le parcours natif sur les deux plateformes. Les builds natifs longs n'ont pas été lancés.

## Vérifications

- `php -l backend/app/Repositories/ContentRepository.php` et `php -l backend/public/index.php` : réussis, aucune erreur de syntaxe.
- Formatage Dart des sept fichiers concernés : réussi avec accès au cache des dépendances.
- `flutter analyze --no-pub` : premier passage avec 3 avertissements de style/import, corrigés. Analyse ciblée des sept fichiers Dart modifiés ensuite : **aucun problème**.
- `flutter test --no-pub` : **124 tests réussis** après adaptation des tests qui attendaient l'ancien catalogue YouTube. Le test `replays never query the YouTube catalogue` vérifie qu'aucun appel YouTube n'est lancé depuis l'ancienne section Rediffusions. Un nouveau test vérifie que le catalogue VOD refuse une autre origine, un type média incohérent et une réponse sans déclaration de source hébergée.
- `php backend/tests/hosted_replay_policy.php` : réussi; vérifie l'origine du site, les extensions MP4/HLS et le rejet de YouTube et d'un sous-domaine trompeur. `php backend/tests/client_features.php` : réussi.
- Essais natifs Android/Windows, streaming MP4/HLS réel, téléchargements, comptes fidèles et serveur de production : **non exécutés / non implémentés**. Aucune preuve de fonctionnement natif ou d'absence de régression complète n'est revendiquée.

Les modifications sont confinées au dépôt SmartDTM. Aucun appel d'écriture au serveur ni à la base de production Losambo Connect n'a été effectué. L'absence de régression fonctionnelle complète ne peut être confirmée sans tests du catalogue et essais natifs sur des médias autorisés.
