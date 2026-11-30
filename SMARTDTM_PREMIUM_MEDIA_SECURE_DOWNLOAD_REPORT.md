# SMARTDTM — média protégé et téléchargements privés

**État au 29 novembre 2026 : implémentation locale en cours de recette, jalon non validé en production.** Aucune modification n'a été effectuée sur Hostinger ou sur Losambo Connect. Les anciens MP4 publics restent accessibles jusqu'à un basculement autorisé et vérifié.

## 1. Interfaces modifiées

- Catalogue Web : cartes vidéo avec miniature 16:9, titre, date, durée disponible et action de lecture.
- Page Web vidéo : lecteur après connexion d'un compte fidèle, contrôlé par cookie `Secure`, `HttpOnly`, `SameSite=Lax` et route PHP protégée.
- Playlist Web : lecteur unique, sélection manuelle des titres et présentation sombre responsive. La vidéo suivante ne démarre pas automatiquement.
- Page de partage `/v/{code}` : logo, titre, miniature et ouverture dans SmartDTM ; **aucun lecteur MP4 sur cette page**.
- Flutter : cartes 16:9, lecteur `media_kit` avec lecture/pause, progression, avance/recul de 10 secondes, volume, plein écran et bouton « Relire la vidéo ». L'écran vidéo conserve Bible et notes.

L'administration de publication et les tables de playlists existantes sont réutilisées. Aucun second catalogue ni second module d'administration n'a été créé.

## 2. Comptes et autorisation serveur

L'inscription libre par e-mail et mot de passe demandée est implémentée par `smartdtm_members`, séparé des administrateurs. Les mots de passe sont hachés avec `password_hash`; les jetons aléatoires de 32 octets ne sont enregistrés en MySQL que sous forme de SHA-256, expirent après sept jours et sont révocables par déconnexion. L'inscription et la connexion ont une limite de débit par IP. La migration additive `backend/database/migrations/019_smartdtm_member_media_auth.sql` est **préparée, non exécutée sur la production**.

`GET|HEAD /api/v1/media/replays/{id}/stream` et `/download` vérifient compte actif, église, statut publié, droits, validité temporelle, fichier MP4 vérifié et chemin privé. `/download` vérifie en plus `download_allowed`. La route admin de prévisualisation vérifie la permission `replays.manage`. Les requêtes `Range` reçoivent une réponse partielle en lecture par blocs de 64 Kio sans charger le MP4 entier en mémoire. Aucun chemin physique n'est renvoyé au client.

`SMARTDTM_SECURE_MEDIA=false` reste la valeur par défaut ; ce dispositif n'est donc **pas actif sur le serveur actuel**. `backend/storage/.htaccess` refuse l'accès HTTP au stockage privé quand Apache/LiteSpeed applique ces règles. Une racine située hors du document root reste préférable si Hostinger le permet.

## 3. Stockage privé et téléchargement

Le nouveau flux Flutter utilise `SecureOfflineVideoStore` sous le dossier de données applicatives `offline-v2`. Le fichier de transfert `.sdtm.part` et le fichier final `.sdtm` sont chiffrés par blocs AES-256-GCM. Chaque bloc possède un nonce généré par la bibliothèque, un tag d'authentification et des données associées comprenant l'église, le membre, la vidéo et l'index du bloc. La clé de 256 bits est générée sur l'appareil et sauvegardée avec `flutter_secure_storage`, sans clé intégrée au code. Une copie n'est marquée complète qu'après comparaison de la taille et du SHA-256 attendu par l'API. Le transfert peut être annulé et repris au dernier bloc chiffré complet avec `Range`, si le serveur renvoie une plage cohérente. Les doublons sont refusés.

La lecture locale ne produit aucun MP4 déchiffré sur disque : un serveur éphémère sur `127.0.0.1` déchiffre en mémoire et sert les plages HTTP à `media_kit`. Son chemin comprend un jeton aléatoire, et il est fermé avec le lecteur. « Mes téléchargements » permet lecture et suppression ; la sélection d'une vidéo préfère la copie locale lorsque l'identité du compte hors ligne correspond. L'authentification réseau expirée n'empêche pas la lecture d'une copie déjà autorisée sur l'appareil. La miniature est conservée localement si son téléchargement est possible. Ce mécanisme réduit l'accès aux fichiers en clair ; il ne constitue pas un DRM et ne bloque ni la capture d'écran ni un appareil compromis.

Les anciens composants `OfflineVideoStore` et `PrivateVideoDownloader` (`offline-v1`) ne sont pas utilisés par la nouvelle interface. **Les anciens téléchargements en clair éventuellement déjà présents sur des appareils ne sont pas supprimés automatiquement**, afin de ne pas effacer des données utilisateur sans recette de migration.

## 4. Partage et liens profonds

Le lien partagé est un code opaque AES-GCM lié à l'église ; il ne porte ni chemin MP4, ni jeton membre, ni clé locale. `/api/v1/share/{code}` ne renvoie que l'identifiant, le titre et la miniature d'une vidéo publique valide. Android déclare une intention HTTPS `/v/` et un protocole `smartdtm://`. Flutter résout le code puis ouvre la fiche vidéo, qui applique ensuite l'autorisation du lecteur. La validation automatique Android exige le fichier `/.well-known/assetlinks.json` et la véritable empreinte SHA-256 de la **clé de signature publiée**. Le script `scripts/generate-android-assetlinks.ps1` prépare ce fichier une fois l'empreinte fournie ; elle n'est pas connue ici, donc aucun fichier fictif n'a été déployé.

Sur Windows, `scripts/register-smartdtm-windows-protocol.ps1` enregistre `smartdtm://` pour l'utilisateur courant et l'exécutable installé. Cette inscription n'a pas été exécutée sur un poste de recette. Un lien HTTPS dans un navigateur Windows affiche la page de présentation et son bouton d'ouverture ; il n'est pas prétendu qu'il déclenche automatiquement toutes les installations Windows.

## 5. Migration préparée pour les MP4 existants

`backend/bin/migrate-protected-mp4.php` réalise par défaut un **dry-run**. Avec `--apply`, il copie les MP4 locaux reconnus vers la racine protégée, compare taille et SHA-256 avant/après, puis complète les métadonnées manquantes. Il ne supprime aucun original ni ancienne copie publique. Le modèle `backend/deploy/replays-deny-public.htaccess` retire l'accès aux anciennes URL **uniquement après** vérification des lecteurs Web, Android et Windows et autorisation du déploiement. Les caches publics d'anciennes URL peuvent continuer à servir des copies jusqu'à purge ou expiration.

La publication directe MP4 continue d'utiliser le module existant `DirectMp4Publisher`; seule sa destination finale change lorsque le mode protégé est activé. HLS n'est pas encore servi par cette nouvelle route protégée.

## 6. Fichiers modifiés ou préparés

- Backend : `backend/public/index.php`, `backend/app/Controllers/MemberMediaController.php`, `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Services/MemberAuthService.php`, `backend/app/Services/ShareLinkService.php`, `backend/app/Repositories/ContentRepository.php`, `backend/config/config.php`, `backend/.env.example`, `.htaccess` du backend et de `public`, `backend/storage/.htaccess`, migration `019_smartdtm_member_media_auth.sql`, script `migrate-protected-mp4.php`, vues publiques vidéo/playlist/partage, CSS/JS associés, `backend/tests/member_media_http.php` et sa fixture.
- Flutter : `lib/app/app.dart`, modèle/DTO/URL VOD, `member_account.dart`, `hosted_video_player.dart`, `member_video_player.dart`, `offline_preferred_player.dart`, `offline_replay_actions.dart`, `my_downloads_screen.dart`, `secure_offline_video_store.dart`, `vod_playlists.dart`, `screens.dart`, `pubspec.yaml`, `pubspec.lock`, AndroidManifest, `android/app/src/main/res/xml/network_security_config.xml` (exception locale `127.0.0.1`) et fichiers de registre de plugins générés.
- Scripts : `scripts/build_windows.ps1`, `scripts/generate-android-assetlinks.ps1`, `scripts/register-smartdtm-windows-protocol.ps1`.

## 7. Vérifications locales exécutées

- PHP : tests `member_auth.php`, `member_media_http.php`, `share_link.php`, `secure_catalog.php`, `direct_mp4.php`, `direct_finalize.php`, `vod_catalog.php`, `vod_playlists.php` réussis. Le test HTTP local a confirmé 401 sans jeton, 200 avec jeton, 206 pour `Range`, 403 pour un téléchargement interdit et 401 pour un jeton invalide. Syntaxe PHP des routes et vues modifiées validée. Syntaxe JavaScript des deux lecteurs Web validée avec `node --check`.
- Flutter : `test/secure_offline_video_store_test.dart` réussi, y compris chiffrement au repos, altération refusée, lecture locale HTTP Range, y compris au-delà du premier bloc, et reprise chiffrée après annulation. `test/hosted_media_url_test.dart` réussi. Analyse Dart ciblée des fichiers touchés : `No issues found!`.
- Windows : build debug avec les cinq URL SmartDTM réussi, `build/windows/x64/runner/Debug/smartdtm.exe` produit. La lecture réelle n'a pas encore été observée sur cet exécutable.
- Android : build debug avec les cinq URL SmartDTM réussi, `build/app/outputs/flutter-apk/app-debug.apk` produit. Aucune lecture réelle sur appareil n’a été observée.
- Routes HTTP de production vérifiées pendant ce travail : **aucune**. Vidéos réellement lues sur Android/Windows/Hostinger : **aucune**. Les tests locaux utilisent des octets de démonstration autorisés, pas une vidéo publiée sur Hostinger.

## 8. Limites et recette indispensable

1. Appliquer la migration uniquement à la base SmartDTM visée, après sauvegarde et autorisation. Ne pas intervenir sur Losambo Connect.
2. Déployer le code avec `SMARTDTM_SECURE_MEDIA=false`; vérifier les routes et l'administration. Configurer la racine privée et `SMARTDTM_SHARE_KEY` (clé hexadécimale aléatoire de 32 octets), sans l'inclure dans l'application.
3. Exécuter `php bin/migrate-protected-mp4.php` en lecture seule, examiner chaque résultat, puis `--apply` uniquement après autorisation. Comparer les fichiers et les droits d'accès sur Hostinger.
4. Activer le mode protégé sur une recette HTTPS. Tester `GET /api/v1/member/me` et `/api/v1/media/replays/{id}/stream` sans et avec jeton, `HEAD`, plusieurs plages `Range`, les téléchargements interdits et permis, les jetons expirés/révoqués et la lecture d'un vrai MP4 sur Web, Android et Windows.
5. Vérifier que l'API catalogue et les playlists renvoient la route protégée, que les nouvelles publications vont bien dans la racine privée et que l'admin peut prévisualiser.
6. Tester les téléchargements sur appareils réels, couper totalement Internet, ouvrir « Mes téléchargements », lire, chercher dans la vidéo, vérifier l'absence de MP4 en clair et tester suppression/reprise. Vérifier la protection effective de la clé par Android et Windows.
7. Générer et publier `assetlinks.json` avec l'empreinte de signature réelle, tester l'association Android. Installer/valider le protocole Windows. Vérifier que `/v/{code}` reste une simple présentation Web.
8. Une fois les clients distribués et la lecture protégée vérifiée, déployer la règle de refus des anciennes URL, vérifier HTTP 403 sur ces chemins et purger les caches. Ne pas appliquer cette règle auparavant.

### Commandes de recette à exécuter seulement sur un environnement autorisé

```bash
php bin/migrate-protected-mp4.php
# Après revue du dry-run, sauvegarde et autorisation de copie :
php bin/migrate-protected-mp4.php --apply

# Sans authentification : HTTP 401 JSON attendu
curl -i 'https://live.fermekilo6.com/api/v1/media/replays/8/stream'
# Avec un jeton fidèle de recette dans une variable locale non affichée :
curl -I -H "Authorization: Bearer $SMARTDTM_TEST_MEMBER_TOKEN" 'https://live.fermekilo6.com/api/v1/media/replays/8/stream'
curl -D - -H "Authorization: Bearer $SMARTDTM_TEST_MEMBER_TOKEN" -H 'Range: bytes=0-1023' 'https://live.fermekilo6.com/api/v1/media/replays/8/stream' -o /dev/null
# Le téléchargement doit renvoyer 403 si download_allowed=0.
```

L’identifiant `8` est un exemple provenant du diagnostic antérieur ; sélectionner une vidéo réellement publiée dans l’environnement de recette. Ne pas coller le jeton, les cookies ou `.env` dans un rapport ou un ticket. Vérifier séparément l’en-tête `Content-Range` et la taille retournée.

### Association Android et protocole Windows

```powershell
.\scripts\generate-android-assetlinks.ps1 -SigningCertificateSha256 '<EMPREINTE_RELEASE_RÉELLE>'
.\scripts\register-smartdtm-windows-protocol.ps1 -ExePath '<CHEMIN_INSTALLÉ>\smartdtm.exe'
```

Le premier script produit `backend/public/.well-known/assetlinks.json`, à déployer seulement après avoir remplacé le paramètre par la véritable empreinte de signature et vérifié son association HTTPS. Le second écrit sous `HKCU` pour le seul utilisateur Windows concerné ; il n’a pas été exécuté ici.

### Limites restantes

- Aucun compte fidèle réel ni migration `019` n’a été appliqué sur Hostinger ; l’API protégée et le cookie Web ne sont validés qu’en environnement local.
- Aucun MP4 réel n’a été lu sur Android ou Windows. Les tests Flutter portent sur des octets de démonstration et la compatibilité `media_kit` avec le proxy local doit être confirmée sur appareils.
- L’empreinte de signature Android manque pour publier une association App Links valide ; l’enregistrement du protocole Windows reste à effectuer sur l’installation distribuée.
- Le flux PHP par blocs doit être éprouvé avec des fichiers de taille réelle sur Hostinger pour mesurer les limites de temps et de débit.
- Les anciens MP4 publics restent consultables avant la bascule et peuvent subsister dans des caches après. Leurs seules copies ne doivent pas être supprimées.
- La vue playlist hors connexion dépend encore du catalogue réseau ; les vidéos téléchargées restent accessibles directement dans « Mes téléchargements ».
- Les téléchargements historiques `offline-v1` en clair éventuels requièrent une stratégie de migration ou suppression explicite après vérification sur les appareils.

**Retour arrière :** conserver les fichiers publics et la configuration précédente jusqu'à la fin de recette. Avant toute nouvelle publication en mode protégé, revenir à `SMARTDTM_SECURE_MEDIA=false` restaure le catalogue historique. Après de nouvelles publications protégées, un simple changement de drapeau ne suffit plus : il faut recopier et vérifier ces nouveaux MP4 vers l'ancien emplacement ou conserver la nouvelle route active. Ne supprimer aucune copie avant une procédure de retour vérifiée.

**Critère final non satisfait à ce stade :** aucune vidéo originale publiée sur un SmartDTM autorisé n'a encore été lue sur Android et Windows avec l'accès public ancien refusé. Le jalon ne doit pas être déclaré terminé.
