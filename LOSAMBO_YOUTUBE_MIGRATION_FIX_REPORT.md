# LosamboConnect — correction du parcours IPTV vers YouTube

Date : 12 novembre 2026. Revue statique du répertoire `C:/Users/jodzo/StudioProjects/losamboconnect` et de sa racine Git. Aucune compilation, aucun test Flutter, aucun appel Google ou serveur de production exécuté pour ce rapport.

## Cause et chemin d'exécution

Les lignes `[IPTV-ORG] Downloading ...` sont écrites exclusivement par `IptvOrgProvider.fetch()` dans `lib/features/channels/data/iptv_org_provider.dart`. Le chemin est `ChannelListScreen` ou l'ancien `HomeScreen` → `channelsProvider` → `channelRepositoryProvider` → `ChannelRepository.fetchFeed()` → `IptvOrgProvider.fetch()`. L'ancien `SearchChannelsScreen` utilise le même provider. `ChannelRepository.fetchDetail()` peut aussi appeler ce fournisseur pour un slug `iptv-org-*`.

Dans les sources actuellement présentes, `MainShell` construit les écrans YouTube, les anciennes routes IPTV redirigent vers `/`, et l'option IPTV du repository vaut `false` par défaut. La commande `flutter run -d windows --dart-define=APP_ENV=production` exécute donc un comportement contradictoire avec ces sources si elle émet encore ces lignes. La cause exacte de ce décalage (autre copie, état de compilation ou autre binaire) ne peut pas être établie sans le journal d'une exécution après cette correction. L'ancienne attribution certaine à un binaire périmé était insuffisamment prouvée.

## Protection ajoutée

- `lib/features/channels/data/iptv_org_provider.dart` refuse désormais `fetch()` en environnement `production`, sauf autorisation explicite réservée aux tests historiques isolés. Ce verrou empêche les téléchargements même si un appelant ancien réactive le repository.
- `lib/main.dart` journalise l'environnement, la source du catalogue et l'état IPTV au démarrage.
- `lib/features/youtube/data/youtube_repository.dart` journalise le début des requêtes PHP et leurs échecs avec endpoint, statut HTTP et type d'erreur, sans URL complète, réponse ni secret.
- `test/iptv_org_integration_test.dart` injecte explicitement l'autorisation historique pour ses seuls tests IPTV. Le test de repli IPTV ne représente pas le parcours principal.

La navigation YouTube, le filtre du cache IPTV et les redirections des anciennes routes, modifiés précédemment, sont toujours présents dans `lib/features/home/presentation/screens.dart`, `lib/features/channels/data/channel_repository.dart` et `lib/app/app.dart`. Les fichiers IPTV/HLS restent disponibles pour les usages historiques isolés.

## Tests introuvables et backend

`backend/tests/youtube.php` et `test/youtube_test.dart` existent dans cette copie, mais sont **non suivis par Git** (`git ls-files` ne les liste pas). Une autre copie ou un déploiement ne les recevra pas tant qu'ils ne seront pas intégrés au suivi/versionnement. Les composants YouTube PHP et Flutter sont également non suivis dans cet état du dépôt.

`backend/public/index.php` raccorde `/api/youtube/channels`, `/api/youtube/live`, `/api/youtube/videos`, `/api/youtube/videos/{id}` et `/api/youtube/channels/{id}/videos` à `YouTubeApiController` et `YouTubeRepository`. Le repository lit `youtube_channels` et `youtube_videos`, limite les chaînes actives et affectées, exclut les vidéos indisponibles et exige un `live` vérifié depuis moins de dix minutes. Flutter dérive la base `/api/youtube` de `https://live.fermekilo6.com/api/v1` pour `APP_ENV=production`, sauf substitution explicite par `CHBP_API_BASE_URL` ou `YOUTUBE_API_BASE_URL`. Le JSON attendu utilise `success`, `data` et `meta`. Ces constats portent sur les sources locales ; le serveur déployé et une éventuelle erreur `YOUTUBE_UNAVAILABLE` n'ont pas été vérifiés ici.

Android utilise le lecteur IFrame YouTube intégré ; Windows ouvre la page officielle dans le navigateur. Le catalogue n'envoie aucune URL YouTube au lecteur HLS. Un direct réel, une vidéo publique et une rediffusion réelle restent à valider sur les appareils.

## Vérification manuelle

Depuis la racine de cette copie du dépôt :

```powershell
git status --short
git ls-files backend/tests/youtube.php test/youtube_test.dart lib/features/youtube/presentation/youtube_catalog_screen.dart
flutter --no-version-check analyze --no-pub
flutter --no-version-check test --no-pub test/youtube_test.dart test/iptv_org_integration_test.dart --dart-define=FLUTTER_TEST=true
php backend/tests/youtube.php
flutter run -d windows --dart-define=APP_ENV=production
```

Au démarrage, vérifier `[LOSAMBO_BOOT] environment=production`, `catalog_source=youtube`, `iptv_enabled=false`, puis les requêtes `[LOSAMBO_YOUTUBE]`. Aucun log `[IPTV-ORG] Downloading` ne doit apparaître. Si les logs de démarrage sont absents, le binaire lancé ne contient pas ces sources. Vérifier ensuite accueil, directs vides ou réels, vidéos, rediffusions, chaînes, recherche, panne PHP et ouverture de lecture sur Windows et Android.
