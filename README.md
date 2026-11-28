# CHBP Connect

Application Flutter de **Congo Hybrid Broadcast Platform** pour la télévision hybride en direct et la vidéo à la demande. Cette Phase 1 est une démonstration locale, multilingue et configurable en marque blanche ; elle n’inclut ni backend, ni authentification, ni DRM.

## Démarrage

Prérequis : Flutter stable compatible Dart 3.8+, Android Studio/Xcode selon la cible.

```powershell
flutter pub get
flutter gen-l10n
flutter run
```

Validation :

```powershell
dart format .
flutter analyze
flutter test
flutter build apk --debug
```

## Architecture

- `lib/app` : racine, routeur `go_router`, thèmes Material 3.
- `lib/core/config` : tenant, direct et rediffusions ; aucune URL dans les widgets.
- `lib/core/localization` : résolution des contenus dynamiques traduits.
- `lib/core/storage` : langue, thème, onboarding, favoris et progression via `SharedPreferences`.
- `lib/features` : accueil, direct, programmes, catalogue, détail, lecteur et paramètres.
- `lib/l10n` : ressources ARB françaises, anglaises et russes générées par `gen_l10n`.

Les modèles et données sont séparés de la présentation. Les futures implémentations API pourront remplacer les sources locales derrière des repositories sans changer le principe des écrans. Le backend cible utilisera des tables normalisées (`replays`/`replay_translations`, `programs`/`program_translations`, etc.).

## Langues et contenus dynamiques

Locales : `fr-FR`, `en-US`, `ru-RU` (codes applicatifs `fr`, `en`, `ru`). Le français est la langue par défaut et le fallback. `LocalizedText.resolve` applique : langue choisie → français → première valeur non vide → chaîne vide. Le choix change à chaud et persiste.

Pour ajouter une langue : créer `lib/l10n/app_<code>.arb` avec exactement les mêmes clés, ajouter la locale et activer son code dans `TenantConfig`. Pour changer la langue par défaut, modifier `TenantConfig.defaultLanguage` et les valeurs initiales du contrôleur de réglages.

Les textes russes utilisent les polices système Material compatibles cyrillique. Les cartes sont flexibles, autorisent plusieurs lignes et emploient l’ellipse seulement aux endroits contraints. Les dates sont produites par `intl`, jamais par des noms de mois codés en dur.

## Marque blanche

Modifier `TenantConfig` pour le nom, l’organisation, le logo et les langues ; `AppTheme` pour les couleurs ; `StreamConfig` pour le direct ; `ReplayConfig` pour la base média et les options. L’identifiant Android temporaire est `cd.chbp.connect` et doit être remplacé avant publication officielle.

L’identité officielle est fournie par `assets/branding/logo/chbp_logo.png`. Le splash natif statique est suivi d’une introduction Flutter courte avec logo et slogan. La vidéo `assets/videos/previews/chbp_preview.mp4` est réservée à la bannière d’accueil, avec fallback de marque si son initialisation échoue.

## Direct MediaMTX

Le lecteur commun repose sur `video_player` et distingue `live`, `replay`, `trailer` et `localDemo`.

- Émulateur Android : `http://10.0.2.2:8888/live/TV/index.m3u8`
- Téléphone physique : `http://IP_DU_PC:8888/live/TV/index.m3u8`
- Tunnel public : `https://DOMAINE_PUBLIC/live/TV/index.m3u8`

Sur téléphone, remplacer `physicalDeviceHlsUrl` par l’adresse LAN du poste MediaMTX et vérifier que les deux appareils partagent le réseau. Android autorise le HTTP local pour le prototype ; en production, employer HTTPS et resserrer la politique réseau.

Configuration locale actuelle : `http://192.168.0.128:8888/live/TV/index.m3u8`. Lancer avec `--dart-define=APP_ENV=local`. La page `/live/TV/` est réservée au navigateur ; Flutter lit obligatoirement `index.m3u8`. Android limite le HTTP clair aux hôtes LAN déclarés dans `network_security_config.xml`.

## Rediffusions, reprise et favoris

Le catalogue fictif contient 12 émissions, 10 programmes et 6 catégories en trois langues. Les modèles acceptent HLS (`https://media.example.com/replays/emission-001/master.m3u8`), MP4 (`https://media.example.com/replays/emission-001.mp4`) et asset local. La progression est transmise périodiquement au stockage par le lecteur ; les cartes proposent la reprise. Favoris et historique sont locaux et effaçables depuis les paramètres.

Les URLs `example.com` sont volontairement fictives : elles valident les états de chargement/erreur sans prétendre fournir un catalogue réel. Les modèles de pistes audio et sous-titres sont préparés mais leur sélection n’est pas opérationnelle en Phase 1.

## Limites et Phase 2

À réaliser ensuite : contrats de repositories et API REST PHP/PDO, schéma MySQL de traductions, portail éditorial avec brouillons et traductions incomplètes, véritables miniatures/vidéos, reconnexion réseau avancée, plein écran natif consolidé et tests d’intégration sur MediaMTX. Restent hors périmètre : paiements, DRM, téléchargement, Chromecast, notifications et synchronisation multi-appareil.

Workflow futur : diffusion → enregistrement/montage → saisie française → traductions anglaise/russe → vidéo, sous-titres et miniature → planification → API multilingue → résolution locale dans CHBP Connect.

## Socle Phase 2

Le mode `mock` demeure le défaut. `AppEnvironment` permet de sélectionner `local`, `development` ou `production`; les URLs d’exemple ne contiennent aucun secret. `ApiClient` normalise les réponses et erreurs, tandis que les écrans consomment progressivement des repositories Riverpod plutôt que HTTP directement. Le package `http` est la seule dépendance ajoutée pour le transport REST.

Backend local : configurer les variables de `backend/.env.example`, migrer MySQL, puis lancer `php -S 0.0.0.0:8080 -t backend/public`. Voir `docs/API_CONTRACT.md`, `docs/DATABASE_SCHEMA.md`, `docs/MEDIAMTX_SETUP.md` et `docs/ENVIRONMENT_SETUP.md`.

## Interface premium 2.1

Le design system officiel est sous `lib/app/theme`. Le splash natif reste statique et rapide ; l’introduction Flutter dure au maximum 2,1 secondes. L’extrait officiel 720p est réservé à `PremiumBroadcastHero`, muet, en boucle et suspendu hors de l’accueil. Voir `docs/BRANDING_GUIDE.md`, `docs/ASSETS_GUIDE.md` et `docs/PHASE_2_1_PREMIUM_UI_REPORT.md`.

## Interface et plein écran 2.2

Le lecteur Direct propose un plein écran paysage immersif qui réutilise le même contrôleur HLS, sans seconde connexion. Le retour Android réduit d’abord le lecteur et restaure le portrait. La navigation principale affiche uniquement cinq icônes, tout en conservant labels accessibles et tooltips traduits. Voir `docs/VIDEO_PLAYER_FULLSCREEN.md` et `docs/PHASE_2_2_UI_FULLSCREEN_REPORT.md`.
