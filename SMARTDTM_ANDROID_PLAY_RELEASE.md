# SmartDTM — version de production 1.0.1 (2)

## Livrables locaux

| Fichier | Usage | Taille | SHA-256 |
| --- | --- | ---: | --- |
| `release/SmartDTM-1.0.1+2-production.apk` | Installation directe sur Android | 364 519 769 octets | `B36CA25EEEF0F82E378CCC87F23950BA59BEC7B974D422B6ABF2DDAD0583B67F` |
| `release/SmartDTM-1.0.1+2-play.aab` | Piste de test interne Google Play | 231 921 575 octets | `4EC92E7A4396C7F0AB03900046E3E4FF81EAD91F0438A85DD62F959DCFDC8A4A` |
| `release/SmartDTM-1.0.1+2-windows.zip` | Application Windows complète | 81 742 737 octets | `22B9154C88DBF9FF8139B3E33BF297F25205D86D0C37E08410CB95CD4606D8F6` |

Les trois fichiers sont construits avec `APP_ENV=production` et les cinq URL SmartDTM : API et VOD `https://eglisedtm.org/api/v1`, site VOD et origine du lecteur `https://eglisedtm.org`, YouTube `https://eglisedtm.org/api/youtube`. La version `1.0.0+1` avec l'ancien domaine est remplacée par cette version. Sous Windows, extraire toute l'archive avant de lancer `smartdtm.exe` ; l'exécutable seul ne contient pas ses DLL et ressources.

## Signature et identité

- Identifiant Android conservé : `com.fraisetech.smartdtv`.
- Version : `1.0.1+2`, Android minimum API 24, cible API 36.
- APK : signature v2 vérifiée avec `apksigner` ; certificat `CN=SmartDTM Upload, O=Eglise DTM, C=CD`, empreinte SHA-256 `9A:50:10:42:89:ED:C1:18:FF:53:EC:BB:F2:7A:3B:08:E7:55:0E:66:C3:F9:11:4E:2D:AF:F4:9A:53:D8:4D:9A`.
- AAB : `jarsigner -verify` retourne `jar verified.` et le code 0.
- Clé et configuration privées : `android/signing/smartdtm-upload.jks` et `android/key.properties`. Elles sont exclues de Git. **Sauvegarder ces deux fichiers dans un lieu privé avant le premier envoi à Play Console.** La clé est nécessaire pour publier les futures versions avec cette identité.

## Changements du dépôt

- `android/app/build.gradle.kts` : signature de production par clé d'envoi et cible API 36.
- `scripts/create_android_upload_key.ps1` : création sans écrasement de la clé d'envoi et de sa configuration.
- `scripts/build_android.ps1` : choix APK/AAB, validation des URL de production et échec explicite si Flutter échoue.
- `lib/core/config/environment.dart` : nouveau domaine par défaut pour l'API et la VOD en production.
- `lib/app/app.dart` et `android/app/src/main/AndroidManifest.xml` : liens `/v/` du nouveau domaine ; anciens liens toujours reconnus.
- `pubspec.yaml` : version `1.0.1+2` pour permettre la mise à jour.
- `backend/.env.example` : exemple des URL publiques du nouveau domaine.
- `backend/public/.well-known/assetlinks.json` : association Android préparée pour l'APK signé directement.
- `scripts/generate-android-assetlinks.ps1` : indication du nouveau domaine de déploiement.

Pour reproduire un build, exécuter `scripts/build_android.ps1` avec `-Format apk` ou `-Format appbundle`, puis les paramètres `-ApiBaseUrl`, `-VodApiBaseUrl`, `-VodSiteUrl`, `-YoutubeApiBaseUrl` et `-PlayerOrigin`. Le script exige des URL HTTPS explicites.

## Vérifications réalisées

- Compilation release APK et AAB : réussies.
- Compilation release Windows : réussie ; l'archive contient `smartdtm.exe`, les DLL et `data/flutter_assets`.
- `apksigner verify --verbose --print-certs` : APK signé et valide.
- `aapt dump badging` : identifiant, version, minSdk et targetSdk conformes aux valeurs ci-dessus.
- `jarsigner -verify` : AAB valide.
- 22 tests Flutter ciblés, puis la suite complète de 166 tests : réussis. Ils couvrent notamment la résolution des médias sur `eglisedtm.org` et le refus d'un hôte étranger.
- `git diff --check` : aucune erreur de mise en forme des changements.
- `adb devices -l` : aucun appareil connecté. L'installation, l'ouverture de l'application et la lecture vidéo Android ne sont donc **pas encore testées**.
- Le lancement du binaire Windows et la lecture vidéo sur Windows ne sont **pas encore testés**.
- Les réponses HTTP de `eglisedtm.org` n'ont pas pu être vérifiées depuis cet environnement : résolution DNS indisponible. L'utilisateur a confirmé que ce domaine héberge le site, les API et les vidéos. Ce build ne prouve pas leur disponibilité réelle.

## Configuration serveur nécessaire

- Sur le serveur du nouveau domaine, définir `APP_URL=https://eglisedtm.org`, `ADMIN_URL=https://eglisedtm.org/admin`, `SMARTDTM_VOD_SITE_URL=https://eglisedtm.org` et vérifier `CORS_ALLOWED_ORIGINS`. Modifier le `.env` serveur par la procédure de déploiement habituelle ; aucun `.env` de production n'a été modifié ici.
- Publier `backend/public/.well-known/assetlinks.json` sous `https://eglisedtm.org/.well-known/assetlinks.json` avec HTTP 200 et `Content-Type: application/json`. Le fichier contient l'empreinte de la clé d'envoi, qui signe l'APK direct. Pour les installations depuis Play, ajouter aussi l'empreinte du **certificat de signature de l'application Play** indiquée par Play Console ; elle peut différer de celle de la clé d'envoi.
- Vérifier par HTTP `https://eglisedtm.org/api/v1/health`, `/api/v1/replays?language=fr`, `/api/youtube/live`, un lien `/v/...` et une URL de lecture vidéo. Les chemins API et les liens doivent être servis réellement par le nouveau domaine.

## Publication en test interne

1. Sauvegarder la clé et `key.properties` hors du poste de développement.
2. Dans Play Console, créer une application nommée SmartDTM si elle n'existe pas, avec le package `com.fraisetech.smartdtv` fourni par l'AAB. Activer Play App Signing lorsque la console le demande.
3. Ouvrir **Tester et publier → Tests → Test interne**, créer une version et importer `release/SmartDTM-1.0.1+2-play.aab`.
4. Ajouter les adresses Google des testeurs, finaliser les informations et déclarations demandées par la console, puis déployer la version sur la piste interne. Partager le lien d'accès de cette piste aux testeurs.
5. Installer l'APK directement sur un téléphone de test, puis vérifier l'ouverture, la connexion aux API, les annonces, les directs, les vidéos, les téléchargements et les notifications. Comparer ensuite avec l'installation depuis le test interne Play.

L'AAB **n'a pas été importé dans Play Console** : l'accès navigateur à la console n'a pas été obtenu. Aucune version n'est disponible sur Google Play à ce stade. Si le compte développeur est un nouveau compte personnel, la publication publique peut aussi nécessiter un test fermé selon les règles de Play Console ; le test interne est distinct de cette exigence.
