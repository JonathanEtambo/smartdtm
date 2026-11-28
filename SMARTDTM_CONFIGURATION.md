# Configuration SmartDTM

## Application Flutter

Les paramètres sont transmis à la compilation. Aucun secret serveur ne doit être placé dans Flutter.

| Variable | Rôle | Exemple de développement |
| --- | --- | --- |
| `APP_ENV` | `local`, `development` ou `production` | `development` |
| `SMARTDTM_API_BASE_URL` | API SmartDTM indépendante, suffixe `/api/v1` | `https://dev.smartdtm.example.org/api/v1` |
| `SMARTDTM_VOD_API_BASE_URL` | Catalogue des vidéos et playlists hébergées, suffixe `/api/v1` | `https://vod.dev.smartdtm.example.org/api/v1` |
| `SMARTDTM_VOD_SITE_URL` | Origine HTTPS des fichiers vidéo et miniatures autorisés | `https://vod.dev.smartdtm.example.org` |
| `SMARTDTM_YOUTUBE_API_BASE_URL` | Catalogue YouTube de cette même instance, si distinct | `https://dev.smartdtm.example.org/api/youtube` |
| `SMARTDTM_PLAYER_ORIGIN` | Origine HTTPS enregistrée pour le lecteur intégré | `https://dev.smartdtm.example.org` |
| `SMARTDTM_REALTIME_URL` | Service temps réel, si déployé | `wss://dev.smartdtm.example.org/realtime` |

Exemple : `flutter run --dart-define=APP_ENV=development --dart-define=SMARTDTM_API_BASE_URL=https://dev.smartdtm.example.org/api/v1 --dart-define=SMARTDTM_PLAYER_ORIGIN=https://dev.smartdtm.example.org`.

Sans `SMARTDTM_API_BASE_URL`, le catalogue et les services réseau refusent de contacter l'ancien serveur. `APP_ENV=local` utilise l'émulateur Android `10.0.2.2:8080` et ne convient pas tel quel à Windows. Configurez une URL explicite pour Windows. Pour la production, fournissez exclusivement l'URL de l'instance et de la base SmartDTM validées.

Le lanceur `scripts/run_windows.ps1` exige les cinq URL SmartDTM sous forme de paramètres (`-ApiBaseUrl`, `-VodApiBaseUrl`, `-VodSiteUrl`, `-YoutubeApiBaseUrl`, `-PlayerOrigin`) ou de variables d'environnement de mêmes noms que le tableau. Il les transmet à Flutter avec `--dart-define` et refuse les valeurs absentes ou non HTTPS. Une compilation Windows avec `flutter run -d windows` sans ces valeurs ne contacte aucun service SmartDTM configuré en production.

## Backend PHP

Copier `backend/.env.example` vers un fichier `.env` local non versionné, puis définir les variables pour une instance SmartDTM séparée : `APP_URL`, `ADMIN_URL`, `DB_HOST`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`, `SESSION_NAME`, `CORS_ALLOWED_ORIGINS`, `STREAM_ALLOWED_HOSTS`, `YOUTUBE_API_KEY` et les clés de messagerie ou de paiement uniquement lorsque leurs services existent. Les hôtes `example.org` sont des exemples et ne sont pas des services opérationnels.

Créer une base MySQL SmartDTM dédiée et des identifiants distincts avant toute migration. Ne pas appliquer les migrations de ce dépôt à la base Losambo Connect. Utiliser le lanceur `php backend/bin/migrate.php` contre la base SmartDTM configurée, après sauvegarde et vérification de l'état des migrations ; il appliquera notamment `013_client_features.sql`, puis `014_smartdtm_prayer_choices.sql` dans cet ordre. Les fichiers SQL de cette copie ne sélectionnent plus la base `chbp`. Le seeder crée un tenant technique SmartDTM en brouillon et aucune chaîne réelle : renseigner les informations officielles dans l'administration avant ouverture au public. Définir une configuration de développement et une configuration de production séparées. Le dépôt ne contient pas de fichier Firebase SmartDTM, de signature Android de publication, de prestataire de paiement, ni de configuration SMTP validée. L'API de prière répond `email_status=not_configured` tant que le fournisseur de messagerie et sa file d'envoi ne sont pas implémentés.

## Publication

Vérifier l'identité Android `com.fraisetech.smartdtv`, fournir une clé de signature de publication SmartDTM, installer le backend dédié, exécuter ses migrations sur cette base seulement, configurer HTTPS et les services externes, puis effectuer les essais réels Android et Windows avant distribution. La configuration Gradle utilise encore une signature de débogage pour `release` et doit être remplacée avant publication.
