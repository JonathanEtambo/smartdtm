# Audit de migration CHBPConnect → LosamboConnect

Date : 13 octobre 2026 (Africa/Kinshasa). Phase 1 uniquement.

Référence inspectée : `f6a200bda89e236a8aee971f98959b53dbe2e487`. Arbre Git propre au début de l'audit. Aucun `AGENTS.md` trouvé dans le dépôt ni dans les répertoires parents contrôlés.

**Décision proposée : faire évoluer le projet existant, sans reconstruction. Attendre la validation de ce rapport avant toute modification du code, des données ou de l'infrastructure.** Les propositions ci-dessous ne sont pas des fonctionnalités déjà réalisées.

## 1. Périmètre, méthode et conclusion

Inventaire par `rg --files` et `git ls-files`, lecture des points d'entrée, imports, modèles, contrôleurs, services, vues, configurations, migrations et tests. Le dépôt contient 458 fichiers suivis, 66 fichiers sous `lib/`, 13 fichiers de tests Flutter, 69 fichiers PHP et 11 migrations SQL décrivant 30 tables métier/techniques. Le lanceur de migrations crée en plus `schema_migrations`.

L'audit porte sur le code local. Il ne confirme ni le schéma effectivement appliqué en production, ni les droits sur les flux, ni la validité des domaines, ni l'état des comptes YouTube/Facebook. Aucune connexion à la base configurée, aucune migration, aucun déploiement et aucun test sur le serveur de production n'ont été effectués. Les secrets et fichiers `.env` réels n'ont pas été lus. Les archives APK/ZIP locales ne prouvent pas la compatibilité du commit actuel et n'ont pas été exécutées.

Le socle réutilisable est significatif : Flutter/Riverpod/GoRouter, lecteur HLS/MP4, catalogue de rediffusions, préférences et progression locales, backend PHP/PDO, administration, upload MP4, programmation, catégories et journal d'audit. La séparation par `tenant_id` existe déjà ; elle permet de représenter une première église sans ajouter un système multi-tenant complexe.

Les principaux écarts sont :

- IPTV-org intégré directement au catalogue Flutter et activé par défaut.
- Plusieurs chemins de sous-titrage couplés au lecteur et aux compteurs de spectateurs.
- Accueil et programme encore partiellement alimentés par des données de démonstration.
- Aucune intégration de lecteur officiel YouTube/Facebook constatée.
- Aucun cache vidéo hors ligne, chiffrement de médias, gestion de quota ou coffre de clés constaté.
- Statut de direct non fiable de bout en bout ; incohérence `live`/`online` entre API et site public.
- Administration des rediffusions incomplète et contrôles d'accès/publication à consolider avant les contenus privés.
- Analyse statique Flutter réussie, mais suite de tests d'interface en échec ; aucune lecture réelle sur appareil validée par cet audit.

## 2. Architecture actuellement constatée

```text
Flutter : main.dart → ProviderScope → ChbpApp → GoRouter / MainShell
  ├─ accueil + programmes ───────────────→ mock_data.dart (encore utilisé)
  ├─ channels → ChannelRepository ───────→ API PHP + IptvOrgProvider / M3U
  ├─ replays → RestReplayRepository ─────→ API PHP + cache JSON de métadonnées
  ├─ CommonVideoPlayer → video_player ──→ URL HLS/MP4 autorisée par le lecteur
  │    ├─ FullscreenVideoPage (même contrôleur)
  │    ├─ LiveEngagementService ─────────→ PHP : captions + live-viewers
  │    ├─ IA locale ─────────────────────→ FFmpegKit + Sherpa ONNX
  │    └─ sous-titres distants ───────────→ Python FastAPI + WebSocket
  ├─ RealtimeController (optionnel) ─────→ Node / ws : présence, réactions, captions
  └─ SharedPreferences ─────────────────→ langue, thème, favoris, progression

Backend : Apache → public/index.php → services / repositories PDO → MySQL
  ├─ API /api/v1 (principalement publique)
  ├─ /admin : session PHP + permissions + CSRF + vues PHP
  └─ fichiers MP4 / miniatures ──────────→ public/uploads/replays (URLs publiques)

Streaming fourni : OBS → RTMP MediaMTX → HLS :8888 → Cloudflare Tunnel
Python séparé : FFmpeg → faster-whisper → LibreTranslate → WebSocket
Flask / PythonAnywhere : simulation de sous-titres par polling, pas d'ASR réel
```

### 2.1 Organisation du dépôt

| Chemin | Responsabilité constatée | Orientation |
|---|---|---|
| `lib/main.dart`, `lib/app/app.dart` | Initialisation des préférences, Riverpod, application et routes | Conserver, adapter marque/navigation |
| `lib/app/theme/` | Couleurs, typographie, espacements, rayons, ombres, thèmes | Réutiliser |
| `lib/core/config/` | Environnements, marque, options, URLs et configuration streaming | Adapter sans casser les identifiants |
| `lib/core/network/`, `core/api/`, `core/errors/` | HTTP, enveloppe API, résolution d'URL, erreurs | Conserver et harmoniser |
| `lib/core/storage/preferences.dart` | Paramètres, favoris et progression | Conserver les clés existantes |
| `lib/core/localization/`, `lib/l10n/` | Textes localisés FR/EN/RU et code généré | Conserver la localisation de l'interface |
| `lib/features/home/presentation/` | Splash, onboarding, cinq onglets, accueil, programmes, catalogue/détails/lecteur replay, paramètres | Découper progressivement le grand `screens.dart` |
| `lib/features/channels/` | Chaînes propres + IPTV, filtres, recherche, lecteur de chaîne | Réutiliser pour les sources de culte ; retirer l'IPTV |
| `lib/features/replays/` | Modèles, DTO, repository REST/mock et providers | Étendre |
| `lib/features/video_player/` | Lecture partagée, plein écran, reprises réseau, engagement | Conserver et découpler |
| `lib/features/subtitles/` | ASR local, modèles, extraction audio, API/WS, overlay | Désactiver puis retirer après validation |
| `lib/features/realtime/`, `realtime-gateway/` | Présence et réactions en mémoire ; transport de sous-titres | Conserver seulement si besoin produit confirmé |
| `chbp_subtitle_engine/` | FastAPI, Flask de test, Whisper, LibreTranslate, Docker, tests | Retrait ciblé du sous-titrage |
| `backend/app/` | Contrôleurs admin, repositories, services, validation, vues | Réutiliser ; corriger les contrats et autorisations |
| `backend/public/`, `backend/index.php` | Front controller, site public, administration, setup, assets, uploads | Adapter |
| `backend/database/` | Migrations 001–011, deux seeders, un rollback 010 | Préserver l'historique |
| `backend/bin/` | Installation, migration, sauvegarde, diagnostics, lint, smoke tests, tâches planifiées | Réutiliser après examen des effets de bord |
| `streaming/` | MediaMTX, scripts Windows, heartbeat et exemple de tunnel | Option de diffusion existante, pas un nouveau serveur à installer |
| `android/`, `ios/`, `macos/`, `windows/`, `linux/`, `web/` | Projets hôtes Flutter | Présence ne signifie pas validation fonctionnelle |
| `assets/`, `src/images/`, `docs/` | Logos, splash, vidéos de marque, documents historiques | Réutiliser les composants ; remplacer les médias de marque après accord |
| `test/` | Tests unitaires/widgets et tests de contrat simulés | Conserver/adopter aux nouvelles fonctionnalités |
| `scripts/` | Répertoire présent, aucun fichier identifié lors de l'inventaire initial | Pas de pipeline déduit de ce seul dossier |

Les anciens rapports sous `docs/` sont du contexte, pas des preuves actuelles. Par exemple, `RUNTIME_VALIDATION.md` indique encore l'absence de PHP local, alors que PHP est disponible pendant cet audit ; `DATABASE_SCHEMA.md` s'arrête à 008 alors que 009–011 existent.

### 2.2 Entrée, routes et écrans Flutter

`main()` charge `SharedPreferences`, injecte `sharedPreferencesProvider` et lance `ChbpApp`. `MaterialApp.router` supporte FR/EN/RU, thèmes clair/sombre/système et résolution de langue avec repli français.

Routes déclarées dans `lib/app/app.dart` :

| Route | Écran |
|---|---|
| `/splash` | `SplashScreen`, route initiale |
| `/onboarding` | `OnboardingScreen` |
| `/` | `MainShell` |
| `/channel/:slug` | `ChannelPlayerScreen` |
| `/channels/search` | `SearchChannelsScreen` |
| `/replay/:id` | `ReplayDetailScreen` |
| `/watch/:id` | `ReplayPlayerScreen` |

`MainShell` utilise un `IndexedStack` : Accueil, Chaînes/Direct, Programmes, Rediffusions, Paramètres. `LiveScreen` et `ProgramsScreen` sont aussi ouverts avec `Navigator`. Le plein écran est une route locale partageant le contrôleur existant.

Constats concrets dans `screens.dart` :

- `HomeScreen` utilise `programs.first`, les listes `programs`/`replays` de `mock_data.dart`, y compris pour les dernières vidéos et « continuer à regarder » ; seule la section de chaînes est reliée au repository réel.
- `ProgramsScreen` reste alimenté par les données mock ; ses puces de dates n'ont pas de changement de filtre implémenté.
- `ReplaysScreen` utilise le repository réel hors environnement mock, recherche localement sur la liste chargée et filtre popularité/favoris. Le filtre « récent » n'ajoute pas de logique propre.
- `RestReplayRepository.getReplays()` demande une seule page `/replays`, sans navigation vers les suivantes. Le serveur limite par défaut à 20 éléments.
- `ReplayDto` ne remplit pas plusieurs champs présents dans `Replay` (`isPremium`, popularité, compteur, fenêtres d'accès, pistes). Le `video_type=external` SQL retombe sur `VideoType.mp4`.
- `ReplayPlayerScreen` sauvegarde la position, mais `CommonVideoPlayer` ne reçoit aucune position initiale et ne fait pas de `seekTo` de reprise. La sauvegarde de progression ne prouve donc pas une reprise effective.
- Les interrupteurs autoplay, lecture suivante et qualité automatique de `SettingsScreen` ont des callbacks vides. Aucune bibliothèque hors ligne ni réglage de quota n'existe.

## 3. Dépendances et compatibilité réelle

Versions ci-dessous : contraintes de `pubspec.yaml`, puis versions résolues de `pubspec.lock` quand elles diffèrent. Aucune mise à jour de dépendance effectuée.

| Dépendance directe | Version | Usage et décision proposée |
|---|---|---|
| Flutter, flutter_localizations | SDK ; Dart `^3.8.1` | Base et localisation à conserver |
| `cupertino_icons` | `^1.0.8` | Icônes ; suppression seulement après contrôle des usages |
| `intl` | `0.20.2` | Dates/localisation à conserver |
| `go_router` | `17.0.0` | Navigation à conserver |
| `flutter_riverpod` | `3.3.2` | État/injection à conserver |
| `shared_preferences` | `2.5.3` | Préférences/métadonnées, pas des clés cryptographiques |
| `video_player` | `2.10.1` | Lecteur partagé à conserver initialement |
| `connectivity_plus` | `7.3.1` | Indication de réseau, ne prouve pas l'accès Internet |
| `http` | `1.6.0` | API et catalogues, partagé |
| `web_socket_channel` | `3.0.3` | Sous-titres ET temps réel ; pas de retrait aveugle |
| `crypto` | `^3.0.6` → `3.0.7` | SHA-256 des modèles ASR ; aucun chiffrement vidéo constaté |
| `ffmpeg_kit_flutter_new_audio` | `^2.4.4` → `2.5.2` | Extraction audio ASR ; retrait possible après découplage |
| `path_provider` | `2.1.5` | Modèles ASR/fichiers temporaires ; réutilisable pour le cache privé |
| `sherpa_onnx` | `1.13.4` | Reconnaissance locale ; candidat au retrait |
| `flutter_test`, `flutter_lints` | SDK, `^5.0.0` | Tests/analyse à conserver |
| `flutter_launcher_icons`, `flutter_native_splash` | `^0.14.4`, `^2.4.7` | Régénération future des assets de marque |

Le lock contient `video_player_android 2.8.15`, `video_player_avfoundation 2.8.4`, `video_player_web 2.4.0`. Aucun backend vidéo Windows/Linux n'est configuré dans leurs registrants. Le package officiel indique Android/iOS/macOS/web, pas Windows/Linux ; ce constat ne vaut pas promesse de compatibilité des versions présentes. [Documentation du plugin](https://pub.dev/packages/video_player).

Autres runtimes : PHP sans Composer/framework repéré, autoload local `Chbp\` ; Node ESM avec `ws ^8.21.3` et lock npm ; Python avec FastAPI `0.116.1`, uvicorn `0.35.0`, pydantic `2.11.7`, pydantic-settings `2.10.1`, faster-whisper `1.2.0`, httpx `0.28.1`, requests `2.32.5`, pytest `8.4.1`, pytest-asyncio `1.1.0`, ruff `0.12.9`. Flask `3.1.2` est déclaré dans le fichier PythonAnywhere distinct. Docker installe FFmpeg et expose FastAPI ; Compose ajoute LibreTranslate avec une image `latest` non figée.

| Plateforme | État constaté | Validation à prévoir |
|---|---|---|
| Android | Projet complet, `minSdk=24`, `compileSdk=36`, NDK fixé ; APK historiques présents | Priorité proposée pour le prototype vidéo/cache, tests sur téléphone réel |
| iOS | Projet Xcode et paramètres réseau local/orientation | Build/signature sur macOS, codecs, stockage et lecture chiffrée |
| macOS | Projet et AVFoundation transitif ; entitlement `network.client` absent des fichiers inspectés | Corriger/valider les accès réseau, build sur macOS |
| Web | Scaffold présent ; imports `dart:io` et ASR/FFI transitifs non isolés du lecteur | Build à vérifier, isoler les modules natifs, tester HLS selon navigateur |
| Windows/Linux | Scaffolds et plugins ASR présents ; pas de backend `video_player` repéré | Choix explicite du lecteur avant de promettre la lecture vidéo |

Aucun build Android/iOS/macOS/web/desktop ni test de décodage vidéo matériel effectué ici. Aucun CI versionné trouvé. Les tests Runner iOS/macOS sont présents mais non exécutables dans cet environnement Windows.

## 4. IPTV, sous-titrage et traduction : périmètre de retrait

### 4.1 IPTV réellement présent

`IptvOrgProvider` télécharge quatre playlists : Congo (`countries/cd.m3u`), français, anglais et russe. `M3uParser` lit `#EXTM3U`/`#EXTINF`, nom, logo, groupe et identifiants. Le fournisseur accepte les URLs HTTPS, limite les listes internationales et construit des identifiants négatifs stables. Les chaînes sont marquées `online` dès l'import, sans test du flux.

`ChannelRepository` fusionne backend et IPTV-org, déduplique par identifiant/URL/nom et met le catalogue en cache sous `chbp.channels.cache.v2`. Il ouvre les slugs `iptv-org-*` directement depuis le fournisseur. `ENABLE_EXTERNAL_PUBLIC_CHANNELS` vaut `true` par défaut, sauf désactivation explicite des tests. Recherche et filtres sont définis dans `channel_query.dart` et `channel_screens.dart`.

Côté PHP, `ExternalChannelProviderInterface`, `ManualProvider`, `ExternalChannelImportService` et `ExternalStreamUrlValidator` existent. L'import crée des lignes `draft`, invisibles, `pending_review`. **Aucun appel au service d'import dans le routeur, aucun formulaire d'upload M3U utilisateur ni table spécifique de fournisseurs/playlist constatés.** L'intégration IPTV opérationnelle dans le code est principalement côté Flutter, en plus du CRUD générique de chaînes externes.

Retrait proposé après accord : désactiver le fournisseur, éliminer la branche IPTV du repository et les sections Congo/international, adapter filtres/routes/tests, puis supprimer `iptv_org_provider.dart` et `m3u_parser.dart`. Les anciens catalogues locaux doivent être ignorés/filtrés lors de la transition pour ne pas réafficher l'IPTV après une panne. Ne pas effacer l'historique utilisateur ni les lignes SQL historiques sans procédure approuvée.

**Ne pas confondre playlist IPTV M3U et manifeste HLS `.m3u8` : HLS doit rester pris en charge. Ne pas supprimer tout `features/channels/`.**

### 4.2 Quatre chemins de sous-titrage

| Chemin | Fichiers et comportement | Action proposée |
|---|---|---|
| Sous-titres saisis par l'administrateur | PHP `LiveCaptionService`, `LiveCaptionController`, vue `admin/captions/index.php` ; polling Flutter par `LiveEngagementService` | Retirer UI/appels/endpoints après transition ; archiver les données |
| ASR sur appareil | `ai_model_manager.dart`, `ffmpeg_audio_extractor.dart`, `on_device_asr_service.dart`, `on_device_ai_subtitle_engine.dart` | Retirer après détachement du lecteur et arrêt des tâches |
| Moteur Python distant | `SubtitleApiClient`, `SubtitleWebSocketClient`, `SubtitleController`, `chbp_subtitle_engine/app/` | Désactiver côté client puis décommissionner le service après validation |
| Passerelle Node | `realtime-gateway/src/subtitles/providers.js`, messages `subtitle_*`, `RealtimeController.subtitles()` | Retirer la partie captions ; conserver éventuellement présence/réactions |

Le modèle ASR déclaré pèse 365 438 543 octets avec ses tokens (environ 348,5 Mio), est téléchargé dans `getApplicationSupportDirectory()/ai_models`, puis vérifié par SHA-256. Ce sont des modèles linguistiques, pas un cache de rediffusions. Les WAV temporaires sont en clair et supprimés après traitement.

La traduction locale `SourceTextTranslationService` n'accepte que source=destination : aucune traduction interlangue locale réelle. La traduction distante est implémentée par `LibreTranslateEngine`, avec cache mémoire des textes ; les providers Node de base lèvent « non configuré ». Flask simule des textes et expose du polling, tandis que le client Flutter distant attend un WebSocket : ces deux chemins ne sont pas interchangeables.

**Dépendances à séparer avant suppression :**

- `_startEngagement()` récupère les langues de captions AVANT de rejoindre le compteur de spectateurs ; supprimer l'endpoint captions sans modifier ce code casserait le comptage.
- `live_engagement_service.dart` contient les modèles et appels captions ET viewers.
- `realtime_models.dart` contient aussi `SubtitleSegment`, importé par le moteur local ; le module temps réel est partagé.
- Le rollback `010_live_captions_and_viewers.sql` détruit également `live_viewer_sessions` et `live_viewer_daily_stats` : il ne convient pas au retrait du seul sous-titrage.
- Conserver `http`, `video_player`, `shared_preferences`, la localisation ARB et les traductions éditoriales. `audio_tracks` n'est pas exclusivement du sous-titrage. `path_provider` peut servir au futur cache.
- Prévoir une purge explicite des anciens modèles ASR et fichiers temporaires lors d'une version ultérieure ; ne pas effacer les sous-titres historiques avec les données temporaires.

## 5. Direct et lecteur multimédia existants

`CommonVideoPlayer` valide HTTP/HTTPS (HTTPS en release) et impose `.m3u8` pour `MediaPurpose.live`. Il utilise exclusivement `VideoPlayerController.networkUrl`. Les enums et `MediaMtxConfig` mentionnent d'autres formats, mais aucun lecteur RTMP, RTSP, DASH, WebRTC ou embed officiel n'est implémenté dans ce composant. `localAsset` existe dans les modèles mais n'est pas géré par ce lecteur ; seule la bannière utilise réellement `VideoPlayerController.asset`.

Éléments utiles : chargement, pause/lecture, barre de progression des replays, gestion de connectivité, trois réessais 2/4/6 secondes, compteur de génération contre des initialisations obsolètes, destruction du contrôleur, fullscreen partageant le contrôleur, pause au passage en arrière-plan. `FullscreenVideoPage` restaure le portrait plutôt que l'orientation antérieure : à adapter aux tablettes/desktop.

Limites à corriger :

- `_onVideoValue()` ne traite pas `value.hasError` : les erreurs après initialisation et un buffering durable n'entraînent pas nécessairement la stratégie de reconnexion.
- `dispose()` ne ferme pas explicitement le moteur ASR local ni son abonnement alors que `_stopLocalAiCaptions()` sait le faire.
- Sauvegarde de progression à chaque événement du lecteur, sans limitation des écritures ; retour du réseau pouvant repartir au début d'une rediffusion.
- Le badge du lecteur dépend de `MediaPurpose.live`, pas d'une observation datée du diffuseur. `Channel.isLive` accepte aussi `published`. `Program.isLive` ne vérifie que l'horloge.
- La bannière `PremiumBroadcastHero` affiche une sémantique de direct à partir d'un programme mock et d'une vidéo locale en boucle.

### 5.1 État des sources et infrastructure

`ChannelStreamingService.publicList/publicFind` utilisent `availability_status` (`online/offline/unknown`). `ContentRepository.live` utilise `stream_status` (`live/offline/unknown/misconfigured`). Le formulaire admin permet de saisir ces états ; le heartbeat met à jour URL et date, mais pas ces états. `expireStale()` retourne toujours `0`. Aucune expiration effective des anciens états n'est donc garantie.

`StreamCheckService` inspecte un manifeste puis une référence/segment, avec délais et contrôle initial d'URL. La prévisualisation admin enregistre son résultat dans `availability_status`. Il ne vérifie pas l'évolution du manifeste au fil du temps : un ancien HLS VOD accessible peut être déclaré live. Le contrôle n'est pas un ordonnanceur continu.

Le site public `Views/public/channels/show.php` attend `status === 'live'`, alors que le service renvoie `online` : le lecteur peut être masqué pour une chaîne que Flutter considère en ligne. Le lecteur public utilise `<video>` natif ou `hls.js@1` depuis jsDelivr. Les aperçus des rediffusions sont de simples `<video src>`, sans repli hls.js dédié.

`streaming/mediamtx.yml` expose RTMP `:1935`, HLS `127.0.0.1:8888`, sept segments de deux secondes, chemin `chbp-tv` et `all_others`. Aucun contrôle d'authentification de publication explicite n'y est défini. Les scripts Windows supposent la présence externe de `mediamtx.exe` et `cloudflared.exe`. Le heartbeat PowerShell envoie `online` toutes les 30 secondes sans vérifier la production vidéo. Les configurations Flutter de test utilisent encore `/live/TV/`, tandis que le script principal utilise `/chbp-tv/`.

Le tunnel d'exemple et le backend mentionnent tous deux `live.fermekilo6.com`, mais le routage réellement déployé n'est pas établi. Conserver ces références techniques jusqu'à analyse de la topologie. Aucun enregistrement/transcodage asynchrone de culte n'est constaté dans le backend ; `publish_test_video.bat` est un script de diffusion de test.

## 6. API PHP, administration et sécurité applicative

### 6.1 Endpoints constatés

Routes lues dans `backend/public/index.php` ; préfixe `/api/v1` pour cette première table. Les routes génériques de fin de routeur ne contraignent pas toutes la méthode à GET.

| Route / méthode attendue | Contrat actuel | Migration |
|---|---|---|
| `/health`, `/config`, `/home` | Santé DB, options, agrégation de contenus | Conserver ; harmoniser filtres et marque |
| GET `/channels` | Catalogue public, filtres pays/langue/catégorie/source/featured | Réduire aux sources de culte |
| GET `/channels/{slug}` | Détail public par slug | Maintenir compatibilité |
| GET `/channels/{slug}/programs`, `/schedule`, `/replays` | Contenus liés | Réutiliser |
| `/channels/{id}/live` | Ancien contrat de direct numérique | Harmoniser avec l'observation de source |
| `/programs`, GET `/programs/current`, `/programs/upcoming` | Planning | Réutiliser pour les cultes |
| `/programs/{id}`, `/news/{id}` | `ContentRepository.find` générique | Ajouter les filtres publics appropriés |
| `/replays`, GET `/replays/{id}` | Liste publiée, détail publié | Enrichir le contrat et les règles d'accès |
| `/categories`, `/news`, `/search?q=...` | Catégories, actualités, recherche de replays | Conserver/adopter à la navigation cible |
| POST `/broadcaster/heartbeat` | Bearer serveur, tenant fixé en configuration | Conserver comme signal, pas comme preuve unique de direct |
| GET `/channels/{slug}/captions`, `/captions/{fr\|en\|ru}` | Langues et cue actif | Déprécier puis retirer |
| GET `/channels/{slug}/live-viewers` | Compteur, écrit aussi le pic en DB | Découpler des captions |
| POST `/live-viewers/join`, `/heartbeat`, `/leave` | Jeton de session spectateur | Conserver si métrique utile |

Le motif `{slug}` accepte aussi les chiffres et intercepte `/channels/123` avant le fallback générique numérique ; clarifier ce contrat avant de le maintenir. Le détail replay spécifique précède bien `ContentRepository.find` et vérifie publication/suppression.

Routes web : `/`, `/channels/{slug}`, `/admin/login` GET/POST, `/admin/logout` POST, `/admin`, `/admin/settings` GET, `/admin/audit` et `/{id}`, `/admin/live-captions` GET/POST. CRUD générique des modules `channels`, `programs`, `replays`, `news`, `categories`, `users` : liste/création/détail/édition, POST création/mise à jour, POST `archive`/`restore`. Création/upload replay et aperçu ont leur contrôleur spécialisé ; prévisualisation de chaîne appelle le vérificateur HLS. Aucun endpoint DELETE ni suppression physique de replay constaté. `/setup` est un installateur protégé par activation, jeton, HTTPS et fichier de verrouillage ; ne pas l'exécuter pour une migration.

Enveloppe JSON réutilisable : `success`, `data`, `meta`, `error`. `ApiClient` attend encore un champ `message` absent de la réponse PHP et remplace les erreurs par des messages génériques : harmoniser sans supprimer les champs consommés par les anciennes versions.

### 6.2 Administration des rediffusions : acquis et manques

`ReplayController.store` permet titre, description, chaîne, programme, catégorie, langue, miniature, durée, URL ou fichier MP4, statut et dates de publication/expiration. Upload via `move_uploaded_file`, pas de chargement complet de la vidéo en mémoire PHP. `UploadService` contrôle erreur, taille, MIME avec `finfo`, extension, noms aléatoires et réserve de disque ; limites configurables 50 Mo vidéo / 5 Mo image par défaut.

Les fichiers vont dans `backend/public/uploads/replays/{tenant}/{année}/{mois}/`. Les `.htaccess` bloquent les scripts et le listing, **pas la lecture anonyme du MP4**. Aucun stockage objet, URL signée, CDN configuré, multipart résumable, traitement de codecs ou queue de transcodage constatés. Le nom aléatoire ne constitue pas un contrôle d'accès.

La création spécialisée écrit `replay_translations`, mais l'édition générique n'expose ni titre/description ni édition des traductions. Elle n'expose pas non plus tous les champs prévus par le contrôleur (`broadcast_at`, miniature, etc.). Le champ SQL `view_count` existe ; aucun mécanisme d'incrément des lectures de rediffusion n'a été identifié. Archivage par `deleted_at` disponible, route de restauration existante, pas de véritable suppression avec rétention/collecte des fichiers. Un statut `scheduled` ne déclenche pas à lui seul une publication automatique : aucune tâche de publication correspondante repérée.

### 6.3 Protections présentes

- PDO, exceptions et requêtes préparées ; noms de modules/champs/sorts contrôlés dans le CRUD.
- `password_hash/password_verify`, renouvellement d'identifiant de session au login, verrouillage après échecs, expiration d'inactivité configurable, cookies HttpOnly/SameSite et Secure configurable.
- Permissions côté serveur par rôle dans `Permission::GRANTS`, tenant admin issu de la session, filtrage tenant sur les opérations principales.
- CSRF sur les formulaires admin, échappement HTML fréquent, erreurs centralisées et journalisation PHP.
- Audit des créations/modifications/archives/logins avec masquage des champs sensibles usuels.
- Limitation par fichiers verrouillés pour heartbeat diffuseur, join et heartbeat spectateur. Jetons spectateur aléatoires, seulement leur hash en DB.
- CORS par liste d'origines ; headers de sécurité et CSP Apache ; vérification initiale d'URL HLS.

### 6.4 Écarts prioritaires constatés statiquement

Ces constats sont issus de la lecture du code, sans exploitation ni validation contre une base active.

| Priorité | Preuve dans le code | Conséquence / action préalable |
|---|---|---|
| Haute | `ContentRepository.replays`, `ChannelStreamingService.replay/channelReplays` filtrent statut/suppression mais pas toutes les dates ni `is_premium` | Des fenêtres de publication/expiration et droits ne sont pas appliqués uniformément ; centraliser la politique de visibilité et d'accès |
| Haute | URLs permanentes sous `public/uploads/replays`, absence d'authentification des fidèles dans `ApiClient` | Impossible de qualifier les médias privés/premium de protégés ; ajouter droits serveur et origine privée avant cette offre |
| Haute | `ReplayController.store` et CRUD prennent `channel_id/program_id/category_id` fournis sans contrôle systématique de leur appartenance au tenant | Valider chaque relation côté serveur ; une liste HTML filtrée n'est pas une autorisation |
| Haute | `tenant_admin` possède `users.manage` ; formulaire rôle libre ; `AdminValidators::user` ne limite pas les rôles assignables | Chemin d'attribution de `super_admin` non restreint dans le code inspecté ; séparer administration d'utilisateurs et élévation de rôle |
| Haute | `StreamCheckService.check` valide l'URL initiale mais suit des références absolues de manifestes sans même contrôle | Risque SSRF via sous-manifeste/segment ; valider chaque ressource et résolution DNS, y compris IPv6 et redirections |
| Moyenne | `ContentRepository.find` ne filtre pas publication ; `programs` ne filtre pas les états publics ; ancien `live()` n'impose pas les droits/visibilité de la nouvelle liste | Unifier tous les chemins publics, y compris `/home` et anciennes routes |
| Moyenne | `ContentRepository.search` réutilise `:q` trois fois alors que PDO désactive l'émulation ; DTO de recherche attend plus que `id/title` ; client envoie `lang`, serveur lit `language` | Risque d'erreur de requête native et résultats incomplets ; reproduire en MySQL isolé puis corriger le contrat |
| Moyenne | Permissions codées en PHP ; `roles/permissions/role_permissions/admin_sessions` non consultées par l'auth courante | Le schéma ne prouve pas des permissions dynamiques ni une révocation de session active après désactivation du compte |
| Moyenne | FastAPI start/stop/WS sans authentification dans le code lu ; Flask protégé différemment et client sans Bearer | Ne pas exposer le moteur comme un service protégé ; sa désactivation devra précéder son retrait |
| Moyenne | CSP `script-src` sans inline mais formulaires avec `onsubmit` ; pas de politique d'embed externe ; génération d'URL à partir de `HTTP_HOST` | Confirmation d'archive potentiellement bloquée selon déploiement ; adapter handlers/CSP et origine canonique |
| Moyenne | Signature Android release utilisant la clé debug ; MediaMTX sans auth de publication explicite | Bloquants de mise en production à examiner sans changer les secrets pendant l'audit |

La limitation du login porte surtout sur le compte connu ; une limitation IP globale n'est pas appelée pour cette route. `Csrf::verify` compare aussi une chaîne vide à une valeur de session absente si un token vide est explicitement fourni : durcir le contrôle de présence. Les actions admin et leur audit ne partagent pas systématiquement une même transaction. Les métriques Node sont éphémères et ne doivent pas être présentées comme un décompte financier/audité.

## 7. MySQL : inventaire et stratégie de migration

### 7.1 Migrations présentes

| Migration | Évolution |
|---|---|
| `001_initial_schema.sql` | 18 tables : contenus, tenants, sources/pistes, utilisateurs, favoris, progression |
| `002_admin_auth_and_permissions.sql` | Champs de compte, unicité globale email, rôles/permissions/sessions |
| `003_program_scheduling.sql` | Programme, fuseau, état, suppression logique, indices |
| `004_replay_publication_workflow.sql` | URLs, images, dates, premium, workflow, compteur, suppression logique |
| `005_news_and_translations.sql` | Actualités et traductions |
| `006_branding_and_stream_settings.sql` | Branding tenant, URLs/états de chaîne, paramètres |
| `007_audit_logs.sql` | Journal d'administration |
| `008_indexes_and_constraints.sql` | Catégories et indices de traduction |
| `009_streaming_test_channels.sql` | Champs HLS/heartbeat/visibilité + UPDATE de la chaîne démo tenant 1 |
| `010_live_captions_and_viewers.sql` | Sessions/cues captions et sessions/statistiques spectateurs |
| `011_multichannel_catalog.sql` | Origine, droits, disponibilité, catégorie et indices de chaînes |

Deux seeders : `001_roles_permissions.sql` remplit les rôles/permissions, pas les associations `role_permissions` ; `002_demo_tenant_categories.sql` insère tenant/chaîne et dix catégories avec traductions. Ils ne doivent pas être rejoués aveuglément pour LosamboConnect. Sur base neuve, la mise à jour de démo 009 précède le seeder qui crée la chaîne `tv` : l'état final doit être vérifié et non déduit des fichiers pris séparément.

### 7.2 Toutes les tables définies et décision proposée

| Tables | Usage constaté et devenir |
|---|---|
| `tenants`, `tenant_settings` | Identité/configuration de l'organisation ; représenter l'église initiale avec le tenant existant |
| `channels`, `channel_translations` | Sources/canaux et textes ; réutiliser pour diffusion de l'église |
| `programs`, `program_translations` | Programmation et descriptions ; réutiliser pour les cultes |
| `replays`, `replay_translations` | Catalogue vidéo et textes ; entité vidéo cible, pas de nouvelle table `videos` redondante |
| `categories`, `category_translations` | Catégories éditoriales ; adapter les libellés sans réaffecter arbitrairement les IDs |
| `presenters` | Structure disponible, mais champs texte `presenter` aussi présents ; vérifier données avant normalisation |
| `media_sources` | Liens replay/channel, type, URL, source par défaut ; non utilisé par les chemins de lecture actifs inspectés ; candidat à extension après inventaire réel |
| `subtitle_tracks` | Historique de pistes ; désactiver l'usage, préserver les lignes |
| `audio_tracks` | Pistes audio distinctes ; ne pas supprimer avec les captions |
| `tags`, `replay_tags` | Modélisation existante ; conserver jusqu'à décision éditoriale |
| `users`, `roles`, `permissions`, `role_permissions`, `admin_sessions` | Auth/RBAC prévu ; auth effective partiellement différente, à harmoniser |
| `favorites`, `watch_progress` | Tables disponibles mais Flutter stocke localement ; pas d'API de synchronisation constatée |
| `news`, `news_translations` | Module indépendant ; conserver données, décider sa visibilité hors navigation principale |
| `audit_logs` | Réutiliser pour toutes les actions LosamboConnect |
| `live_caption_sessions`, `live_caption_cues` | Données historiques à archiver, pas à convertir en sessions de culte |
| `live_viewer_sessions`, `live_viewer_daily_stats` | Compteurs séparables du sous-titrage, à conserver si utiles |
| `schema_migrations` | Créée par l'outil PHP, pas par les SQL ; préserver et vérifier l'historique |

### 7.3 Mécanisme existant et précautions

`bin/_database_tools.php` trie les SQL et mémorise `migration:<nom>` ou `seeder:<nom>`. Il retire les `CREATE DATABASE` et `USE chbp` historiques pour rester dans la DB configurée. Pas de checksum ni verrou de déploiement global. Les DDL ne sont pas enveloppés dans une transaction ; une erreur peut laisser une migration partiellement appliquée et non enregistrée.

`migration-status.php`/`migration-preflight.php` appellent `ensureMigrationTable()` : ces commandes peuvent écrire, malgré leur nom de diagnostic. Le preflight ne couvre que 001–009 ; `schema-audit.php` vérifie seulement une partie des champs. Ne pas les interpréter comme une validation des 30 tables.

`backup-database.php` produit un SQL avec structures/données/triggers, mais sans snapshot transactionnel cohérent de l'ensemble, sans sauvegarde des vidéos et sans preuve de restauration. Le dump peut inclure beaucoup de données et dépend du buffering PDO. Compléter la procédure de sauvegarde et tester une restauration avant tout changement de schéma.

### 7.4 Stratégie cible proposée, non exécutée

1. Obtenir un inventaire **en lecture seule** du schéma réellement déployé (`SHOW CREATE TABLE`, indices, contraintes, historique), des volumes et des fichiers ; contrôler doublons, références orphelines et liens entre tenants. Ne pas présumer que 011 est appliquée.
2. Sauvegarder base + médias + configuration par la procédure d'exploitation, puis restaurer dans une base de préproduction isolée. Ne pas lancer l'actuel test d'intégration avec une configuration de production.
3. Garder les IDs, slugs, `tenant_id`, contrats existants et noms physiques tant que possible. Le nom visible « Église » peut correspondre à `tenants`. Une entité `churches` ne se justifiera que si une organisation doit héberger plusieurs églises distinctes.
4. Migrations additives numérotées **après la dernière version réellement appliquée**, normalement 012+. Ne pas réécrire 001–011. Étendre `media_sources` pour fournisseur, identifiant externe, URL de lecture, activation/priorité et observations ; traiter ses relations/contraintes après contrôle des données. Maintenir les anciennes colonnes URL pendant la transition.
5. Réutiliser `programs` pour titre/description/horaire/miniature de culte. Ajouter une table de sessions de diffusion uniquement pour les occurrences réelles et observations (source, début/fin réels, état `scheduled/live/ended/unavailable`, date/méthode de vérification). Une session de captions n'est pas une session de culte.
6. Étendre `replays` pour fournisseur, version de contenu, politique hors ligne et droits ; introduire une référence de stockage structurée seulement pour les médias hébergés. Une table `media_assets` peut être justifiée par les originaux, variantes, clés objet, codecs, tailles et empreintes ; les miniatures simples peuvent rester des références existantes.
7. Backfill explicite et contrôlé des sources connues ; ne pas deviner qu'une URL arbitraire est « hébergée et cachable ». Refuser le cache tant que propriété/autorisation ne sont pas établies. Vérifier nombres de lignes et correspondances avant changement de lecteur.
8. Nouveaux champs optionnels dans l'API v1 ou version distincte si rupture ; bascule progressive par configuration. Ne jamais stocker les clés d'ingestion dans la réponse publique.
9. Retirer l'IPTV/captions de l'expérience, conserver les données dans la première migration. Une éventuelle suppression SQL fera l'objet d'un lot séparé, avec sauvegarde, impact et validation.
10. Retour arrière prioritaire par désactivation du nouveau parcours et ancienne version compatible avec les colonnes ajoutées. Pas de rollback `DROP TABLE` automatique ; restauration uniquement suivant procédure testée et fenêtre d'écriture maîtrisée.

Les états/fragments de cache propres à un appareil restent locaux. Réutiliser `watch_progress` seulement si la synchronisation entre appareils devient un besoin validé.

## 8. Solution proposée pour les directs et rediffusions

### 8.1 Fournisseurs et statut

Introduire une abstraction de source autour du lecteur existant : fournisseur (`hosted_hls`, `hosted_mp4`, `youtube`, `facebook`, puis autres adaptateurs explicitement validés), identifiant/URL canonique de lecture, capacités, droits et politique de cache. Séparer fournisseur, format et propriété : un flux HLS tiers n'est pas automatiquement cachable.

| Source | Lecture proposée | Vérification du direct | Hors ligne |
|---|---|---|---|
| HLS autorisé | Lecteur existant consolidé | Vérifier manifeste, segments, progression et fraîcheur ; distinguer VOD et live ; observations à durée de validité limitée | Seulement VOD hébergée/éligible, après prototype |
| MP4 hébergé | Lecteur partagé puis source privée adaptée | Rediffusion, pas d'étiquette live | Première cible du cache privé |
| YouTube | Embed officiel/IFrame API dans une surface compatible | API serveur : métadonnées de direct, dates réelles et disponibilité d'embed ; gérer quotas/erreurs | Désactivé |
| Facebook | Intégration officielle ou ouverture de la publication autorisée | À confirmer avec les capacités/permissions du compte ; état indisponible si non vérifiable | Désactivé |
| OBS/Streamlabs | Ingestion vers fournisseur existant ou MediaMTX retenu | Signal de publication + vérification de lecture | Ne pas traiter RTMP/RTMPS comme une URL de lecture |

YouTube fournit une IFrame API et des métadonnées `liveStreamingDetails`/`status.embeddable`. Préserver ses contrôles, son identité et les exigences de contexte/Referer ; ne pas extraire d'URL vidéo. [IFrame API](https://developers.google.com/youtube/iframe_api_reference?hl=en), [métadonnées vidéo](https://developers.google.com/youtube/v3/docs/videos), [identification du lecteur](https://developers.google.com/youtube/terms/required-minimum-functionality).

Le téléchargement/cache audiovisuel YouTube n'est pas une capacité à activer par défaut ; ses politiques l'interdisent sans autorisation écrite préalable et interdisent le hors-ligne via ce type de client. [Politiques YouTube](https://developers.google.com/youtube/terms/developer-policies?authuser=2&hl=en).

La page officielle Meta a renvoyé HTTP 429 lors de la vérification. La compatibilité Facebook Live sur les plateformes cibles reste donc **à confirmer**, pas acquise. Prévoir un adaptateur désactivable et un lien vers la publication si l'embed n'est pas disponible ; aucune extraction ni cache durable. [Documentation Meta à revalider](https://developers.facebook.com/docs/plugins/embedded-video-player/).

L'administration doit séparer publication éditoriale, source activée et état technique observé. Ajouter titre/description/miniature/date de culte, fournisseur, référence autorisée, source principale et date de dernière vérification. Une URL configurée, une prévisualisation ancienne ou un horaire ne suffisent pas à afficher « EN DIRECT ». Après expiration d'une preuve, afficher indisponible/état non confirmé, sans inventer une fin effective.

### 8.2 Publication de rediffusions

**Mode externe :** enrichir `replays` et son formulaire, stocker un identifiant fournisseur canonique, utiliser son lecteur officiel, traiter refus d'embed/géoblocage/retrait. Afficher « Lecture en ligne » et masquer les commandes de cache.

**Mode hébergé :** réutiliser métadonnées et permissions admin, mais stocker les vidéos dans une origine privée. PHP gère l'autorisation, les métadonnées et la finalisation ; un upload direct multipart vers stockage objet/CDN est à privilégier pour les longs cultes. Confirmer taille, type réel, droits sur l'objet et intégrité à la finalisation. Ne pas publier un fichier avant validation. Prévoir nettoyage des uploads abandonnés et erreurs compréhensibles. Transcodage HLS/miniatures en tâche asynchrone seulement si nécessaire ; pas dans une requête web PHP.

Choisir stockage/CDN sur mesures (durée moyenne, qualité, public, volume mensuel, coût de sortie et région) avant engagement. Aucune infrastructure ni dépendance lourde installée durant l'audit.

## 9. Stratégie réalisable de cache vidéo privé

### 9.1 Point de départ réel

Le cache actuel est constitué de JSON de catalogue (`chbp.replays.cache.v2`, `chbp.channels.cache.v2`, `chbp.channels.iptv_org.v1`) et de préférences. `ReplayConfig.enableDownloads=false`. Pas de fichiers vidéo téléchargés par l'application, d'index de fragments, de quota, de coffre de clés ou de validation d'accès hors ligne repérés. Le buffer interne du lecteur ne prouve pas un téléchargement complet et n'est pas un cache privé contrôlé.

Le téléchargement des modèles ASR démontre un usage de Range/checksum, mais n'est pas réutilisable tel quel : en reprise il accepte HTTP 200 aussi bien que 206 sans vérifier `Content-Range`, et stocke en clair. Ne pas transformer ce code directement en cache sécurisé.

### 9.2 Proposition technique

Commencer par des **MP4 hébergés et versionnés**, compatibles avec des accès par plages, puis étudier HLS VOD. Construire un prototype de source de données de lecture avant de promettre un comportement identique sur toutes les plateformes.

1. Politique fournie par le serveur : `cache_allowed`, version immuable du média, taille, droits, durée de licence hors ligne et identifiant de ressource. Vérifier publication, utilisateur/église et entitlement avant de délivrer l'accès. Les métadonnées publiques ne suffisent pas pour les vidéos privées.
2. Index local transactionnel (par exemple SQLite, bibliothèque à choisir en phase 2), indépendant de `SharedPreferences` : utilisateur, replay/source, version, variante, fragments validés, tailles, état, dernière lecture, expiration, référence de clé et erreurs.
3. États explicites : `not_cached`, `partial`, `complete`, `expired`, `corrupt`. `complete` uniquement lorsque toutes les plages requises de la version/variante sont présentes et authentifiées ; un seek peut laisser des trous. Pour HLS : manifeste VOD figé, init segments, piste audio et tous les segments nécessaires.
4. Stockage dans le répertoire privé de l'application, noms internes opaques, aucune écriture dans Downloads/galerie. Exclure les médias/clés des mécanismes de sauvegarde ou migration inappropriés. Les fichiers temporaires persistants doivent déjà être chiffrés.
5. Chiffrement authentifié éprouvé, par exemple AES-GCM par fragment via bibliothèque auditée/API native. Clé aléatoire par contenu/version, nonce unique pour chaque chiffrement avec cette clé, tag d'authentification vérifié avant utilisation, identité/version/index/longueur liés en données associées. Définir la gestion des nonces lors des reprises : ne jamais réutiliser un nonce pour un contenu modifié. [Référence NIST GCM](https://csrc.nist.gov/pubs/sp/800/38/d/final).
6. Clé de contenu enveloppée/protégée par le coffre de plateforme ; pas dans le code ni les préférences. Versionner les enveloppes, traiter rotation, perte de clé, réinstallation et changement d'utilisateur.
7. Écrire les fragments chiffrés puis valider atomiquement l'index ; reprise après crash sans état `complete` erroné. Vérifier taille et intégrité, invalider seulement les fragments corrompus et les reprendre si l'accès est encore permis.
8. Une même couche fournit les octets au lecteur et remplit le cache, avec déduplication des requêtes concurrentes. Éviter le lecteur réseau + un second téléchargement complet en parallèle, qui doublerait le trafic.

### 9.3 Lecture sans fichier complet en clair

`video_player` tel qu'utilisé n'expose pas ici un branchement sur un cache chiffré. Une simple dépendance de cache de fichiers ne résout pas ce problème.

- **Android, priorité proposée :** adaptateur Media3/ExoPlayer avec `DataSource` qui lit/déchiffre les fragments en mémoire et ne demande au réseau que les plages manquantes. Media3 fournit des mécanismes de téléchargement/cache, mais le chiffrement/authentification et la politique d'accès restent à intégrer. Keystore protège les clés selon capacités de l'appareil. [Media3](https://developer.android.com/media/media3/exoplayer/downloading-media), [Keystore](https://developer.android.com/privacy-and-security/keystore).
- **iOS/macOS :** étudier un adaptateur AVFoundation/`AVAssetResourceLoader` pour le MP4 par plages, clés protégées par Keychain. La faisabilité HLS doit être évaluée séparément : ne pas extrapoler un prototype MP4 à HLS. [Resource loader](https://developer.apple.com/documentation/avfoundation/avassetresourceloader), [Keychain](https://developer.apple.com/documentation/security/keychain-services).
- **Windows :** choisir d'abord un lecteur supporté et une source de données privée. Protéger les enveloppes avec un mécanisme utilisateur tel que DPAPI, en conservant des ACL adaptées. Cela ne protège pas contre un processus hostile du même utilisateur. [DPAPI](https://learn.microsoft.com/en-us/windows/win32/SecCrypto/example-c-program-using-cryptprotectdata).
- **Linux :** aucun lecteur valide ni coffre retenu dans ce dépôt ; proposition en ligne seulement tant qu'une combinaison de stockage de clés/lecteur n'est pas validée.
- **Web :** proposer d'abord la lecture en ligne. Le stockage navigateur, ses évictions et son modèle de sécurité ne permettent pas de promettre le même cache privé que sur appareil natif. Le plugin ne permet pas `VideoPlayerController.file` sur Web. [Limites Web du plugin](https://pub.dev/packages/video_player).

Un proxy local loopback pourrait être étudié comme alternative de prototype, mais expose une surface locale et exige jeton éphémère, liaison loopback stricte, restrictions de requêtes et test des politiques réseau. Il n'est pas retenu comme garantie de protection. **Ne pas déchiffrer tout le film dans un fichier temporaire clair pour le passer au lecteur.** Les octets décodés existent nécessairement en mémoire ; appareil compromis, capture vidéo et droits administrateur limitent la protection. Ce système n'est pas un DRM inviolable.

### 9.4 Hors ligne, quota et bande passante

Un contenu intégralement validé peut être lu sans réseau tant que sa licence locale reste valide. À la reconnexion : revalider version et droits, invalider les contenus retirés/expirés. Hors ligne, une révocation serveur immédiate est impossible ; proposer une durée maximale explicite et traiter les reculs d'horloge comme une anomalie demandant revalidation. L'expiration d'une URL signée de transport et celle de la licence hors ligne sont deux choses différentes.

Ajouter « Ma bibliothèque » : cache complet/partiel, progression, reprise, suppression, historique local. Paramètres : quota configurable par configuration produit et utilisateur, espace occupé, marge libre minimale, Wi-Fi seulement, purge et nombre de téléchargements concurrents. Éviction LRU des contenus non verrouillés, expirés d'abord ; ne pas supprimer un fragment en cours de lecture. Ne pas fixer arbitrairement une taille initiale sans données d'usage.

Reprise HTTP : Range + validation de 206/`Content-Range`, version/ETag fort ou empreinte applicative ; `If-Range` lorsque pertinent. Si le serveur ignore Range ou change de version, ne jamais concaténer une réponse complète à un fragment existant. Ne pas assimiler l'ETag d'un objet multipart à une empreinte cryptographique universelle.

Pour HLS, identifier la version et la variante sélectionnée, gérer les dépendances et la taille totale ; ne pas déclarer « complet » sur la fenêtre glissante d'un direct. Les manifests/segments signés doivent continuer de respecter la politique d'accès. Cache HTTP des métadonnées avec revalidation, `Cache-Control` adapté et URL d'assets versionnée. Miniatures redimensionnées, pagination côté client/serveur, priorité à la lecture et concurrence bornée.

Le cache local économise les transferts répétés sur un appareil. Il ne remplace pas un CDN et ne supprime pas le coût du premier visionnage. Le dépôt ne permet pas de mesurer aujourd'hui Range/ETag/CDN des fichiers réellement déployés : à tester sur l'origine retenue.

## 10. Matrice des travaux et risques

| Conserver | Modifier | Désactiver / retirer après accord | Développer |
|---|---|---|---|
| Thème, widgets réutilisables, l10n | Branding visible et navigation | Fournisseur IPTV-org/parser M3U | Accueil branché aux données réelles |
| Riverpod, GoRouter, API/PDO | DTO/repositories/contrats publics | Écrans/sections exclusivement IPTV | Adaptateurs YouTube/Facebook |
| Lecteur et fullscreen partagé | Réessais, état live, ressources, reprise | ASR FFmpeg/Sherpa, modèles, overlays | Sources/sessions vérifiées et source principale |
| Préférences/favoris/progression | Catalogue paginé et catégories | Python captions + LibreTranslate | Upload objet, validation/transcodage si besoin |
| `tenants/channels/programs/replays` | Règles d'accès/dates et relations tenant | Endpoints/admin captions | Cache chiffré, clés, licences et bibliothèque |
| Admin/auth/audit/uploads comme base | Formulaires d'édition et workflow | Messages captions de la passerelle | Quota/LRU/Wi-Fi/reprise/intégrité |
| Compteurs si besoin confirmé | Migration additive et tests | Dépendances exclusivement retirées | Tests de lecture réelle et livraison contrôlée |

Risques déterminants :

1. **Compatibilité des installations :** changer les identifiants casse mises à jour, stockage local et droits de clés. Conserver IDs et signature compatible.
2. **Données historiques :** mappings manuels des chaînes/contenus, DDL non transactionnels, rollback 010 destructif ; restaurer une sauvegarde avant d'approuver une migration.
3. **Confidentialité des vidéos :** médias publics aujourd'hui ; résoudre accès serveur et origine avant chiffrement local.
4. **Réalité du direct :** plusieurs états incohérents et tests HLS ponctuels ; une seule politique d'observation datée et de fraîcheur.
5. **Cache multiplateforme :** coût principal = intégration du lecteur et des clés, pas seulement téléchargement ; prototype Android puis iOS avant généralisation.
6. **Infrastructure/coûts :** mutualisé PHP adapté aux métadonnées, pas à présumer capable de transcoder/servir massivement ; stockage/CDN à dimensionner.
7. **Tests trompeurs :** tests simulés et lecture de source ne valident pas une vraie coupure réseau, fullscreen matériel ou cache chiffré.
8. **Fonctionnalités partagées :** retrait captions susceptible de casser viewers ; retrait IPTV susceptible d'emporter les chaînes de l'église.

## 11. Identité : portée du futur renommage

À renommer visuellement après accord : `TenantConfig`, `TenantBrandingConfig`, textes ARB, `ChbpLogo`, splash/onboarding/accueil, dialogues, `pubspec.yaml` description, logos et assets générés, label Android, noms affichés iOS/macOS/Windows/Linux, `<title>`/manifest Web, vues et titres PHP, configuration `APP_NAME` par défaut et documentation. Régénérer les fichiers l10n/assets via leurs outils au lieu d'éditer seulement les sorties générées.

À conserver provisoirement :

| Identifiant | Valeur constatée |
|---|---|
| Package Dart | `chbp_connect` (imports de tests inclus) |
| Android applicationId/namespace | `cd.chbp.connect` ; `MainActivity` déclare ce package malgré son ancien chemin de fichier |
| iOS/macOS Bundle ID | `com.jdev.chbpconnect.chbpconnect` |
| Linux application ID | `com.jdev.chbpconnect.chbpconnect` |
| Binaires desktop | `chbpconnect` |
| Préférences | `chbp.language`, `chbp.theme`, `chbp.onboarded`, `chbp.favorites`, `chbp.playback.*`, caches versionnés |
| Backend | namespace `Chbp`, DB par défaut `chbp`, cookie `chbp_admin`, `/api/v1`, IDs/slugs existants |
| Intégrations | `CHBP_*` dart-defines, IDs WS `chbp:*`, chemins/tunnel/domaines existants |

Aucune intégration Firebase n'a été repérée dans les sources/dépendances inspectées ; `google-services.json` est ignoré par Git. Cela ne prouve pas l'absence d'une configuration externe privée. Ne modifier ni domaines ni identifiants externes sans inventaire des installations et comptes.

Si un changement technique devient nécessaire : prévoir alias de configuration, lecture des anciennes clés puis migration idempotente vers les nouvelles, compatibilité des deep links et API, validation des signatures et stores, version de transition et tests de mise à jour conservant les données. Les préférences historiques ne doivent pas être effacées simplement pour changer la marque.

## 12. Vérifications exécutées et limites

Environnement observé : Windows ; Flutter `3.32.7`, Dart `3.8.1`, PHP `8.3.31`, Node `22.17.1`, Python `3.10.11`, Ruff `0.12.9`. Les versions installées ne prouvent pas la compatibilité de déploiement.

| Commande réellement lancée | Résultat |
|---|---|
| `flutter --no-version-check analyze --no-pub` | Réussie : `No issues found!` (83,1 s) |
| `flutter --no-version-check test --no-pub --dart-define=FLUTTER_TEST=true` | Échecs d'interface, dernière progression observée `+50 -23` ; exécution interrompue alors qu'un processus de test restait actif. Pas de réussite globale ni de décompte final complet annoncé |
| Sous-ensemble Flutter sans les suites d'interface défaillantes (commande ci-dessous) | 42 tests réussis, `All tests passed!`, code de sortie 0 ; cela ne remplace pas la suite complète |
| `php backend/tests/run.php` | 17 tests, 0 échec |
| `php backend/bin/lint.php` | 69 fichiers PHP vérifiés, aucune erreur de syntaxe |
| `node --test` depuis `realtime-gateway/` | 3 tests réussis |
| `python -m pytest -q` depuis `chbp_subtitle_engine/` | 11 tests réussis |
| `python -m ruff check chbp_subtitle_engine` | `All checks passed!` |

La première invocation Flutter sans `--no-version-check` a lancé une vérification distante du SDK (`git fetch --tags`) et bloqué le démarrage ; elle a été interrompue, puis relancée avec cette option. Aucun upgrade du SDK ou du projet n'a été demandé.

Commande du sous-ensemble diagnostique :

```powershell
flutter --no-version-check test --no-pub --dart-define=FLUTTER_TEST=true --timeout=45s test/channel_query_test.dart test/iptv_org_integration_test.dart test/local_streaming_test.dart test/localization_and_data_test.dart test/mobile_streaming_integration_test.dart test/multichannel_test.dart test/on_device_subtitles_test.dart test/phase2_test.dart
```

Erreurs observées dans les widgets : `FormatException: Message corrupted` à la lecture d'`AssetManifest`, shader `shaders/ink_sparkle.frag` introuvable, assertion de restauration de `FlutterError.onError` dans `channel_responsive_test.dart`. Les suites `phase22_ui_test.dart`, `premium_ui_test.dart`, `settings_and_ui_test.dart` sont concernées par les erreurs de ressources. Les causes exactes entre configuration des tests, ressources générées et SDK restent à isoler ; aucun correctif n'est inclus. Les tests de paramètres recherchent aussi des libellés textuels alors que la navigation masque ses labels : contrat de test à revoir.

`backend/tests/integration.php` n'a pas été exécuté : il charge la DB configurée et insère des lignes (même si un rollback est prévu). Les outils de migration, seed, setup, cleanup, sauvegarde et smoke test distant n'ont pas été exécutés. Les tests PHP unitaires incluent une validation DNS mais aucune connexion à la DB de production. Les tests Node ouvrent seulement une passerelle locale ; les tests Python utilisent des simulations/mocks et ne prouvent pas une transcription réelle.

### 12.1 Couverture à ajouter avant livraison

| Scénario demandé | État actuel de preuve | Validation future |
|---|---|---|
| Direct HLS valide | Machine d'état/configuration testées ; décodage réel non testé | Flux contrôlé sur appareils/navigateurs |
| Direct indisponible | Modèles et retries testés partiellement | 404, manifeste figé, segment absent, expiration d'observation |
| Vidéo externe autorisée | Pas d'adaptateur présent | Embed autorisé/refusé, retrait, restrictions fournisseur |
| Replay hébergé | DTO et URL testés, lecteur réel non testé | MP4/HLS, recherche, seek, source privée |
| Coupure réseau | Machine d'état ; pas d'essai radio réel | Perte réseau, buffering, reprise sans double téléchargement |
| Cache partiel | Absent | Arrêt/reprise, seek créant des trous, changement d'ETag |
| Cache complet | Absent | Couverture totale + authentification de chaque fragment |
| Hors ligne | Absent | Redémarrage app sans Internet, licence valide/expirée |
| Corruption | Absent | Tag/fragment/index altéré, rejet et reprise ciblée |
| Suppression du cache | Absent | Suppression manuelle/LRU sans casser la lecture active |
| Saturation | Contrôle serveur d'upload seulement | Quota/réserve locale, disque plein pendant écriture |
| Accès privé non autorisé | Non protégé de bout en bout | IDOR, relations tenant, accès origine, URL expirée, changement utilisateur |
| Mise à jour ancienne version | Non testée | Préférences/IDs/signature, API ancienne/nouvelle, backfill et rollback |
| Plateformes cibles | Analyse statique seulement | Builds + essais réels sur chaque cible retenue |

## 13. Ordre précis d'implémentation proposé

Chaque lot doit rester déployable/réversible et préserver les contrats nécessaires. Cet ordre commence **après validation du présent audit**.

1. **Phase 2 — Architecture et critères de recette.** Confirmer plateformes de lancement, première église, fournisseur de direct, mode d'hébergement et besoin privé/premium. Formaliser les contrats sources/replays/droits et les limites du hors-ligne. Isoler les tests défaillants et rétablir une référence reproductible avant refactorisation majeure.
2. **Phase 3 — Identité visible.** Renommer en LosamboConnect, régénérer l10n/icônes/splash ; préserver IDs, préférences, domaines et signatures. Tester upgrade et parcours existants.
3. **Phase 4 — Simplification.** Découpler compteurs/captions ; désactiver IPTV et sous-titres, filtrer les caches de catalogue hérités ; retirer appels, UI et dépendances exclusives. Garder données et lecteur partagé. Tester qu'aucun appel IPTV/ASR ne part.
4. **Préparation DB et sécurité de la phase 5.** Restaurer un clone, relever schéma réel et droits, durcir autorisations/relations/publication, approuver et tester les migrations additives. Conserver un retour à l'ancien contrat.
5. **Phase 5 — Direct.** Ajouter sources/sessions et vérifications datées, administration de la source principale, HLS consolidé, erreurs/reconnexion/fullscreen ; puis adaptateurs YouTube/Facebook selon capacités vérifiées. Tester une vraie interruption réseau et la fin du culte.
6. **Phase 6 — Administration des rediffusions.** Unifier création/édition titre-description-date-catégorie-miniature, publication/dépublication/archivage, statistiques ; mode externe puis upload hébergé privé. Ajouter confirmations et gestion des fichiers orphelins. Tester toutes les autorisations.
7. **Phase 7 — Catalogue Flutter.** Brancher accueil/programmes/replays sur les vraies données, pagination/recherche/catégories, historique cohérent et reprise effective. Installer la navigation Accueil / En direct / Rediffusions / Ma bibliothèque / Paramètres.
8. **Phase 8 — Cache privé, en deux jalons.** Prototype lecteur MP4 + fragments chiffrés + clés + licence hors ligne sur Android ; mesurer seek, mémoire et trafic. Puis index, reprise, UI, quota/LRU/Wi-Fi/corruption et plateforme suivante. Étudier HLS VOD après validation ; aucun cache durable externe.
9. **Phase 9 — Optimisation.** Revalidation HTTP, CDN, miniatures, qualités mobiles, concurrence et mesure des octets réellement transférés. Ne pas masquer les téléchargements doubles derrière une animation de cache.
10. **Phase 10 — Recette et préparation de livraison.** Exécuter les 14 scénarios ci-dessus, tester sauvegarde/restauration et ancienne version, documenter les limites, préparer artefacts et plan de retour arrière. Déploiement production soumis à validation séparée.

Livrables ultérieurs, à rédiger avec les décisions validées (pas produits prématurément comme une architecture approuvée) : `LOSAMBO_ARCHITECTURE.md`, `LOSAMBO_DATABASE_MIGRATION.md`, `LOSAMBO_STREAMING_DESIGN.md`, `LOSAMBO_SECURE_CACHE_DESIGN.md`, `LOSAMBO_IMPLEMENTATION_PLAN.md`.

## 14. Arbitrages à valider avec le rapport

- Réutilisation de l'existant et des identifiants techniques ; première église représentée par le tenant existant.
- Retrait IPTV/sous-titres de l'expérience, en préservant lecteur, compteurs utiles et données historiques.
- Priorité proposée Android pour le cache MP4 privé ; autres plateformes engagées seulement après preuve technique, Web initialement en ligne.
- Fournisseur du premier direct et droits sur les vidéos ; disponibilité réelle d'un embed Facebook à confirmer.
- Hébergement des rediffusions (externe, objet/CDN ou combinaison), volumes attendus et budget à préciser avant choix d'infrastructure.
- Besoin réel de contenus privés/premium, durée maximale de licence hors ligne et politique de quota configurables.

**Point d'arrêt : rapport d'audit présenté, attente de validation. Aucun renommage, retrait de code, migration SQL, changement de secret ou déploiement n'est inclus dans cette phase.**
