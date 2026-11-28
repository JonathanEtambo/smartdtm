# CHBPConnect — correction de la migration IPTV vers YouTube

Date : 12 novembre 2026. Revue statique ciblée du dépôt. Aucune compilation Flutter, aucun test automatisé et aucun appel à la clé YouTube n'ont été lancés pendant cette correction, conformément au brief.

## Causes identifiées

- `lib/main.dart` initialise les préférences et l'application ; il ne télécharge pas l'IPTV.
- `lib/features/home/presentation/screens.dart` choisissait encore l'ancien `HomeScreen` et `ChannelListScreen` si la compilation portait `ENABLE_YOUTUBE=false`. Ce parcours lit `channelsProvider` dans `lib/features/channels/presentation/channel_screens.dart`.
- `channelsProvider` construit `ChannelRepository`. Celui-ci appelait `IptvOrgProvider.fetch()` lorsque l'ancien flag IPTV était actif ; le fournisseur émet les logs `[IPTV-ORG] Downloading ...` dans `lib/features/channels/data/iptv_org_provider.dart`.
- Les catégories CD RDC et International proviennent des filtres de l'ancien `SearchChannelsScreen`. Ses liens restaient dans `lib/app/app.dart`.
- Le log `environment player init` vient de `lib/features/video_player/common_video_player.dart`, utilisé par les anciens écrans HLS. Le lecteur YouTube séparé reçoit un ID vidéo officiel et ne lit pas d'URL `.m3u8`.
- Une ancienne compilation Windows conserve ses `dart-define` et son code embarqué. Le dépôt ne permet pas de confirmer les options exactes de l'exécutable que l'utilisateur a lancé. Une nouvelle compilation et installation sont nécessaires.

## Changements

| Fichier | Modification |
|---|---|
| `lib/features/home/presentation/screens.dart`, `lib/core/config/app_config.dart` | Navigation principale fixée à Accueil, Directs, Vidéos, Chaînes, Paramètres ; les anciens écrans IPTV ne sont plus construits par `MainShell` et les deux anciens flags de sélection de catalogue ont été retirés. |
| `lib/app/app.dart` | Les anciens liens `/channel/:slug` et `/channels/search` reviennent au catalogue YouTube au lieu d'ouvrir les écrans IPTV. |
| `lib/features/channels/data/channel_repository.dart` | Fournisseur IPTV désactivé par défaut, même si un ancien flag de compilation était encore présent. Le filtre du cache historique et le refus des anciens slugs IPTV restent en place. L'injection explicite du fournisseur demeure pour les anciens tests isolés. |
| `lib/features/youtube/presentation/youtube_catalog_screen.dart` | Filtre défensif `live` non périmé, état vide « Aucun direct en cours pour le moment », cartes vidéo avec date, durée, état, chaîne et église, logo de chaîne pour les directs, libellés du catalogue actualisés. |
| `backend/app/Repositories/YouTubeRepository.php` | `/api/youtube/live` ne renvoie que les lignes `live` revérifiées depuis moins de dix minutes et sans fin enregistrée ; logo de chaîne ajouté aux métadonnées vidéo. Les contenus `upcoming` restent accessibles par le filtre distinct. |
| `backend/tests/youtube.php`, `test/youtube_test.dart` | Attentes adaptées à la séparation entre programmés et directs actifs ; tests à exécuter manuellement. |
| `docs/YOUTUBE_SETUP.md` | Contrat et navigation actualisés. |

Le code historique IPTV, HLS et les anciennes données MySQL ne sont pas supprimés. `IptvOrgProvider`, `M3uParser`, `ChannelListScreen`, `SearchChannelsScreen` et le vieux lecteur HLS pourront être retirés plus tard, après validation des autres usages.

## Contrat PHP réellement utilisé

`backend/public/index.php` raccorde les routes ; `YouTubeApiController` lit `YouTubeRepository`, qui interroge les tables MySQL `youtube_channels` et `youtube_videos`. Les réponses gardent l'enveloppe `success`, `data`, `meta`, `error`.

| Route | Usage Flutter |
|---|---|
| `GET /api/youtube/channels` | Chaînes actives associées à une église. |
| `GET /api/youtube/live` | Directs actifs récents. |
| `GET /api/youtube/videos` | Vidéos publiées et rediffusions disponibles, paginées et triées par date. |
| `GET /api/youtube/videos/{id}` | Détail par ID local numérique, contenant l'ID YouTube officiel pour le lecteur. |
| `GET /api/youtube/channels/{id}/videos` | Catalogue d'une chaîne active. |
| `GET /api/youtube/videos?type=upcoming` | Diffusions programmées, séparées des directs. |

Les chaînes inactives/non affectées, les vidéos privées, indisponibles et les vidéos non revérifiées depuis 28 jours restent exclues du catalogue public. Une panne PHP produit un état d'erreur et un bouton Réessayer dans Flutter ; aucun repli IPTV n'est exécuté. Les éléments YouTube déjà présents en mémoire restent affichables avec un avertissement de fraîcheur.

## Lecture Windows et Android

Android utilise l'IFrame YouTube officiel dans `webview_flutter`. Le package `webview_flutter` utilisé par le projet prend en charge Android, iOS et macOS, mais pas Windows. Sur Windows, `YoutubePlayerScreen` offre l'ouverture de la vidéo officielle dans le navigateur système via `url_launcher`, qui prend en charge Windows. Il n'y a pas de lecture YouTube intégrée à la fenêtre Windows dans ce jalon ; l'ajout d'une WebView2 demanderait une dépendance Windows et une recette native distinctes. Aucun flux YouTube n'est extrait ou transmis au lecteur HLS.

Sources : [plateformes de webview_flutter](https://pub.dev/packages/webview_flutter), [plateformes de url_launcher](https://pub.dev/packages/url_launcher), [API IFrame YouTube](https://developers.google.com/youtube/iframe_api_reference).

## Synchronisation et critères restant à valider

PHP assure la découverte et la mise à jour ; Flutter lit uniquement MySQL via PHP. Les tâches `sync:videos`, `sync:live` et `sync:status` doivent tourner sur le serveur selon `docs/YOUTUBE_SETUP.md`. Un direct réel ne pourra être validé que lorsqu'une chaîne enregistrée émettra publiquement et que la synchronisation l'aura découvert. Une ancienne diffusion n'apparaît comme rediffusion qu'après confirmation de sa disponibilité par YouTube.

La correction doit être déployée sur le backend pour que `/api/youtube/live` applique son nouveau filtre. La nouvelle compilation de l'application doit remplacer l'ancien exécutable Windows ou Android ; `hot reload` d'un ancien binaire distribué ne suffit pas.

## Vérifications manuelles non exécutées

```sh
php backend/tests/youtube.php
flutter --no-version-check analyze --no-pub
flutter --no-version-check test --no-pub test/youtube_test.dart test/iptv_org_integration_test.dart --dart-define=FLUTTER_TEST=true
flutter run -d windows --dart-define=APP_ENV=production
flutter run -d android --dart-define=APP_ENV=production
```

Vérifier ensuite dans chaque application : absence de logs `IPTV-ORG`, absence de catégories géographiques, liste des chaînes issues de PHP, vidéo publiée lisible, état vide quand aucun direct n'est actif, ouverture d'un direct réel, rediffusion après traitement, et état d'erreur sans retour de l'IPTV. Sur Windows, le bouton ouvre YouTube dans le navigateur. Sur Android, valider le lecteur intégré et son repli externe sur un appareil réel.
