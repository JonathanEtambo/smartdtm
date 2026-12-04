# Centre officiel de téléchargement SmartDTM — état au 4 décembre 2026

## État réel

**Développé et testé localement. Non déployé et non validé en production.** Les routes de distribution du domaine officiel répondent actuellement 404. Aucun APK ou installateur n'a été publié dans MySQL par ce travail. La migration 023 est préparée, non appliquée.

| Contrôle HTTP réel | Résultat observé |
|---|---|
| `https://eglisedtm.org/` | 200, HTML |
| `https://eglisedtm.org/api/v1/health` | 200, JSON `database=true` |
| `https://live.fermekilo6.com/api/v1/health` | 200, JSON `database=true` |
| `https://eglisedtm.org/api/v1/replays?language=fr` | 200, `data=[]` |
| `https://live.fermekilo6.com/api/v1/replays?language=fr` | 200, `data` contient au moins une vidéo |
| `https://eglisedtm.org/telecharger` | 404 |
| `https://eglisedtm.org/api/v1/app-releases/latest` | 404 |
| `https://eglisedtm.org/download/android/latest` et `/download/windows/latest` | 404 |

Ces réponses prouvent que les deux API sont accessibles et que leurs données VOD diffèrent ; elles ne prouvent ni base commune ni base distincte. Vérifier `SELECT DATABASE()` et `SMARTDTM_CHURCH_TENANT_ID` sur **chaque** déploiement avant toute migration. Les URL Flutter de production avaient déjà été configurées pour `eglisedtm.org` dans le travail précédent ; elles ne sont pas modifiées ici.

## Architecture codée

- Le module **Applications & Versions** réutilise `/admin`, les sessions, les permissions, le CSRF et le journal d'audit existants. Seuls `tenant_admin` et `super_admin` ont `app_releases.manage`. Les rôles éditeur, pasteur et membre n'obtiennent pas ce droit.
- L'import HTTP ou SFTP place un APK ou installateur Inno Setup EXE dans un dossier privé extérieur à la racine Web. Le serveur contrôle l'extension, la taille, la structure minimale, la présence durable et le SHA-256 avant de créer un brouillon. La signature Android et l'identité de package doivent être vérifiées avec les outils Android **avant** import ; le serveur PHP n'affirme pas les valider cryptographiquement.
- La publication revérifie taille et SHA-256. Une version de build inférieure ou égale à une publication antérieure du même canal, ou une version sémantique inférieure, est refusée. La comparaison inclut les versions archivées. Un verrou par locataire sérialise les publications MySQL. Le retour arrière est une action distincte et auditée.
- Les fichiers publiés sont servis sans compte par PHP sur `/download/{platform}/latest` ou `/download/{platform}/{id}`, avec `HEAD`, HTTP Range, `Content-Length`, nom de fichier, ETag et cache court pour `latest`. Les versions brouillon et archivées ne sont pas servies. Le compteur mesure les réponses HTTP complètes, **pas les installations**.
- `/telecharger` affiche les versions présentes, l'historique publié et un état vide sans faux lien. La page d'accueil contient les liens Android et Windows seulement si leur fichier publié est présent. Le domaine canonique et les liens officiels de cette fonctionnalité sont `eglisedtm.org`.
- L'API `GET /api/v1/app-releases/latest` renvoie sous le contrat JSON habituel `data.android` et `data.windows`, chacun à `null` ou avec version, build, notes, taille, SHA-256 et URL officielle. Aucun chemin privé n'est exposé.

## Fichiers créés ou modifiés pour ce jalon

Migration : `backend/database/migrations/023_smartdtm_app_releases.sql` (table additive `smartdtm_app_releases`, isolée par `tenant_id`, unicité du build par plateforme et canal, clés de stockage uniques). Aucun fichier binaire n'entre dans MySQL.

Backend : `backend/app/Repositories/AppReleaseRepository.php`, `backend/app/Services/AppReleaseStorage.php`, `backend/app/Controllers/Admin/AppReleaseController.php`, `backend/app/Controllers/AppReleasePublicController.php`, `backend/public/index.php`, `backend/config/config.php`, `backend/.env.example`, `backend/app/Middleware/Permission.php`, `backend/app/Views/layouts/header.php`.

Interfaces : `backend/app/Views/admin/app_releases/index.php`, `backend/app/Views/public/app_downloads.php`, `backend/app/Views/public/home.php`, `backend/public/assets/app-releases-admin.css`, `backend/public/assets/app-releases-admin.js`, `backend/public/assets/app-distribution.css`, `backend/public/assets/app-distribution.js`, `backend/public/assets/app-home-download.css`.

Windows : `windows/installer/SmartDTM.iss`, `scripts/package_windows_installer.ps1`, `scripts/build_windows.ps1` (échec Flutter remonté), `windows/runner/Runner.rc` (éditeur Église DTM). Tests : `backend/tests/app_releases.php`, `backend/tests/fixtures/app_release_preview_router.php`, `backend/tests/fixtures/app_release_admin_preview_router.php`, `backend/tests/fixtures/app_release_http_router.php`, `backend/tests/fixtures/capture_app_downloads.mjs`.

Les nombreuses modifications Git antérieures du projet ont été conservées.

## Artefacts locaux et signatures

| Fichier | Taille | Vérification locale |
|---|---:|---|
| `release/SmartDTM-1.0.1+2-production.apk` | 364 519 769 octets | `apkanalyzer` : `com.fraisetech.smartdtv`, version `1.0.1`, code `2` ; `apksigner verify --print-certs` réussi |
| `release/SmartDTM-1.0.1+2-setup.exe` | 58 221 200 octets | Inno Setup 6.7.4 : compilation réussie ; installation temporaire et désinstallation : codes 0 ; `smartdtm.exe`, `flutter_windows.dll` et `data/flutter_assets/AssetManifest.bin` présents |

Empreinte SHA-256 de l'installateur : `6239E9B51A1269F9625B67A9E89D18A9CCB6179BE765EF38AC263498AB8B68F3`. Le certificat de l'APK est « SmartDTM Upload », SHA-256 `9a50104289edc118ff53ecbbf27a3b08e7550e66c3f9114e2daff49a53d84d9a`. Une clé **d'upload Play** n'est pas nécessairement la clé de signature de l'APK distribué par Play ; pour les mises à jour APK directes, comparer le certificat des APK déjà installés.

L'installateur Windows produit n'a **pas de signature de code**. Le compilateur local affichait « Non-commercial use only » : régler la licence Inno Setup appropriée avant distribution commerciale. Une signature de code reconnue est recommandée pour les utilisateurs Windows ; SmartScreen peut avertir.

## Tests exécutés

- `php backend/tests/app_releases.php` avec les deux artefacts réels : **22 contrôles réussis** (brouillon invisible, publication, dernière version, archivage, retour arrière, refus de version rétrograde, isolation des locataires, permissions, traversée SFTP, extension, structures APK/EXE, import SFTP durable, hash et déplacement). L'import SFTP local a copié l'installateur dans une zone temporaire, vérifié l'empreinte après déplacement puis nettoyé cette copie.
- `php -l` sur les dix fichiers PHP concernés : **aucune erreur de syntaxe**.
- `php backend/tests/public_home.php` : **réussi**.
- `php backend/tests/run.php` : **16/17 réussis** ; échec du cas `pending external channel fields validate`, hors module de distribution. Aucune correction spéculative de cette validation n'a été faite.
- `git diff --check` : **code 0**, avertissements de conversion de fins de ligne seulement.
- Prévisualisation locale de `/telecharger` et `/admin/app-releases` sur Chrome headless : 320, 360, 390, 768, 1024, 1440 px ; aucun débordement horizontal. La page publique montre deux cartes et aucun bouton de téléchargement en état vide. Les captures ont permis de déceler puis corriger une collision de style entre le panneau d'aide et la barre latérale admin. Captures : `backend/tests/artifacts/app_downloads_390.png`, `backend/tests/artifacts/app_downloads_1440.png`, `backend/tests/artifacts/app_admin_390.png` et `backend/tests/artifacts/app_admin_1440.png`.
- Fixture HTTP locale (fichier factice de 1 Mio, distinct des vrais artefacts) : API 200 avec Android `1.0.1` et Windows `null` ; `HEAD /download/android/latest` 200 avec taille et type corrects ; `Range: bytes=0-1023` 206 et 1 024 octets ; brouillon `/download/android/2` 404 ; téléchargement complet de 1 048 576 octets et SHA-256 identique à l'API. Cela vérifie le contrôleur HTTP, sans valider un transfert Hostinger.
- Installation Windows temporaire : **réussie** pour la présence du bundle et la désinstallation. L'ouverture de l'application, la conservation des données après mise à jour et le comportement antivirus n'ont pas été testés.

**Non exécutés** : POST HTTP réel d'APK/EXE sur Hostinger, téléchargement public avec comparaison SHA-256, installation Android depuis la page officielle, mise à jour Android/Windows, test de charge ou débit Hostinger, recette des fonctions My DTM/VOD après déploiement. Aucun test de production n'est déclaré réussi.

## Déploiement et recette Hostinger

1. Sur chaque domaine, relever séparément le répertoire du code, le document root, la base active avec `SELECT DATABASE()`, l'identifiant d'église et les versions de `schema_migrations`. Ne pas toucher à Losambo Connect. Sauvegarder la base SmartDTM ciblée avant la migration. Vérifier que l'API du domaine officiel pointe vers les données voulues : le VOD actuel diffère entre les deux domaines.
2. Définir au besoin `SMARTDTM_APP_RELEASES_PRIVATE_ROOT` et `SMARTDTM_APP_RELEASES_STAGING_ROOT` dans le `.env` du **déploiement SmartDTM**. Les valeurs par défaut sont dans un dossier `smartdtm-private` voisin du dossier backend et hors document root ; le code refuse une racine privée dans le document root réellement vu par PHP Web. Donner à PHP Web les droits lecture/écriture sur ces deux dossiers, sans `777`. Prévoir au moins la taille du fichier plus l'espace de travail, ainsi que le quota et le débit de l'hébergement. Aucun lien statique direct vers ces dossiers.
3. Vérifier sur ce déploiement : `php -i | grep -E 'upload_max_filesize|post_max_size|max_execution_time'`, espace disque et durée maximale du serveur Web. Si l'upload HTTP ne tient pas, déposer l'artefact par SFTP dans le dossier de préparation puis l'importer depuis l'administration. Ne pas placer l'APK/EXE dans `public_html`.
4. Redéployer ensemble les fichiers PHP, vues et assets de production listés ci-dessus, sans déployer les fixtures, captures ou artefacts locaux et sans modifier `.env` ou les comptes d'autres applications. Appliquer uniquement `023_smartdtm_app_releases.sql` à la bonne base SmartDTM après lecture du statut des migrations (`php bin/migration-status.php` et `php bin/migration-preflight.php`). Ne pas lancer toutes les migrations en attente à l'aveugle.
5. Vérifier `/admin/app-releases` avec un administrateur autorisé. Contrôler les refus des comptes My DTM/éditeurs et les jetons CSRF. Importer l'APK déjà vérifié, comparer l'empreinte avec `Get-FileHash -Algorithm SHA256`, puis publier. Faire de même pour l'installateur Windows **après résolution de la licence et de la signature souhaitée**.
6. Contrôler `GET /telecharger`, `GET /api/v1/app-releases/latest`, `HEAD /download/android/latest`, `HEAD /download/windows/latest`, puis deux téléchargements complets. Comparer chaque SHA-256 local au hash de l'administration et à l'API. Tester `Range: bytes=0-1023`, les brouillons (404), l'historique et la version par défaut après une nouvelle publication. Vérifier la page d'accueil et les largeurs mobiles.
7. Installer l'APK sur Android, puis une version au code supérieur signée avec la même identité compatible ; vérifier les données personnelles. Installer Windows, mettre à jour puis désinstaller, en vérifiant les notes, les fichiers téléchargés, My DTM et la Bible. Refaire la non-régression sur annonces, programmes, directs, vidéos, playlists, liens et API.

## Procédure de publication et retour arrière

Pour les prochaines compilations, définir explicitement les cinq URL HTTPS vérifiées dans `SMARTDTM_API_BASE_URL`, `SMARTDTM_VOD_API_BASE_URL`, `SMARTDTM_VOD_SITE_URL`, `SMARTDTM_YOUTUBE_API_BASE_URL` et `SMARTDTM_PLAYER_ORIGIN`, puis lancer `powershell -ExecutionPolicy Bypass -File scripts/build_android.ps1 -Format apk` ou `powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1`. Ces scripts valident la forme des URL et imposent `APP_ENV=production`. En raison de la divergence VOD observée, valider le serveur retenu **avant** un nouveau build. Contrôler l'APK avec `apkanalyzer manifest application-id|version-name|version-code <APK>` et `apksigner verify --print-certs <APK>` ; comparer le certificat au canal de distribution concerné. Après le build Windows, lancer `powershell -ExecutionPolicy Bypass -File scripts/package_windows_installer.ps1`. Ce script vérifie la version du build avant Inno Setup et affiche la taille et le SHA-256. Conserver les artefacts originaux et leurs empreintes.

Dans l'administration, l'import crée toujours un brouillon ; la publication est une action séparée. Pour revenir à une version stable antérieure, choisir **Rétablir** sur sa ligne archivée : la version courante est archivée, l'ancienne redevient publique après vérification du fichier. Les fichiers archivés sont conservés. Pour un retrait sans remplacement, **Archiver** ; la page présente alors la dernière version stable encore publiée, s'il en reste une.

## Limites connues

- Pas de publication ou de test HTTP de bout en bout en production ; `/telecharger` et les nouvelles routes sont encore 404.
- Le serveur PHP valide la structure minimale et l'intégrité, mais ne lit pas les métadonnées signées de l'APK ni une signature Authenticode Windows. L'interface exige une vérification locale avant import.
- Les gros fichiers sont diffusés par PHP par blocs avec Range. Les limites de temps et de débit Hostinger restent à mesurer. Le repli SFTP couvre les limites d'upload, pas une limite de débit au téléchargement.
- Le retour d'un téléchargement HTTP complet ne prouve ni l'installation ni le lancement de l'application.
- La divergence des données VOD entre les domaines exige une vérification séparée des bases, médias, liens et réglages de domaine avant de déclarer la transition terminée.

## Correctif du 4 décembre 2026 — APK refusé par `post_max_size`

Le fichier Android de ce jalon contient **364 519 769 octets**, soit **347,6 Mio** (souvent affichés comme 347 Mo). Le formulaire initial plaçait le fichier entier dans un POST. Le message `Le fichier dépasse la limite PHP post_max_size` démontre que la limite effective de PHP Web sur le déploiement testé était inférieure à cette requête ; sa valeur exacte n'a pas été fournie. La limite applicative `SMARTDTM_APP_RELEASE_MAX_MB=700` n'augmente pas les limites PHP.

**Correction codée :** le JavaScript envoie désormais l'APK ou l'installateur par blocs de 256 Kio à 2 Mio, adaptés à la valeur `post_max_size` affichée par PHP Web. La route authentifiée et protégée par CSRF `POST /admin/app-releases/upload-chunk` réassemble les blocs dans le stockage privé, vérifie leur ordre, taille et propriétaire, puis valide l'artefact et son SHA-256. Le brouillon MySQL et son audit ne sont créés qu'après le dernier bloc et la validation du fichier complet. Un bloc déjà reçu peut être renvoyé sans doubler les octets ; la progression est mémorisée dans la session du navigateur pour reprendre avec le même fichier. Les transferts partiels expirés sont supprimés après 24 heures lors du démarrage d'un nouvel envoi. Le dépôt SFTP reste disponible. Les fichiers concernés sont `backend/app/Services/AppReleaseChunkUpload.php`, `AppReleaseStorage.php`, `backend/app/Controllers/Admin/AppReleaseController.php`, `backend/public/index.php`, `backend/public/assets/app-releases-admin.js` et `backend/app/Views/admin/app_releases/index.php`.

**Tests locaux réellement exécutés :** `php -l` sur les fichiers PHP concernés, `node --check` sur le JavaScript, `php backend/tests/app_releases.php` (22 contrôles réussis), puis deux parcours HTTP avec un APK ZIP **synthétique de 1 700 346 octets**. Le premier a vérifié deux blocs, le renvoi idempotent du premier et le SHA-256 après assemblage. Le second a traversé le contrôleur admin et SQLite : les compteurs de brouillons et d'audits sont restés à `1 → 1` après le premier bloc puis sont passés à `2` seulement après le dernier ; l'ID final était 2. Enfin, le **véritable APK de production de 364 519 769 octets** a traversé ce même contrôleur HTTP local en **174 blocs de 2 Mio au maximum** : SHA-256 final identique et compteur de lignes SQLite `0 → 1`. Le fichier temporaire du test a été nettoyé. Ces résultats ne prouvent pas encore le transfert sur Hostinger.

Fixtures de test ajoutées : `backend/tests/fixtures/app_release_chunk_router.php`, `backend/tests/fixtures/app_release_chunk_controller_router.php` et `backend/tests/fixtures/send_real_apk_chunks.py`. Elles restent hors du déploiement de production.

**À redéployer ensemble :** les six fichiers de production cités ci-dessus, avec le reste du module de distribution si ce déploiement ne l'a pas encore reçu. Ne pas déployer `backend/tests/fixtures/app_release_chunk_router.php` ni `app_release_chunk_controller_router.php`. Vider le cache du navigateur ou recharger sans cache pour obtenir le nouveau JavaScript. Vérifier dans l'onglet Réseau que les requêtes vont à `/admin/app-releases/upload-chunk` et que chacune fait environ 2 Mio ou moins. Si l'ancienne route `/admin/app-releases/upload` reçoit encore les 347,6 Mio, le JavaScript en cache ou le déploiement n'est pas à jour.

**Option immédiate avec l'ancien formulaire :** dans hPanel du site concerné, ouvrir **PHP Configuration → PHP options** et, si le forfait le permet, régler `upload_max_filesize` et `post_max_size` à **512M** ou davantage ; vérifier la valeur PHP Web affichée ensuite dans `/admin/app-releases`. La documentation Hostinger indique que ces options se gèrent dans hPanel et restent plafonnées par le forfait : [gestion des options PHP](https://www.hostinger.com/support/4667515-how-to-manage-php-extensions-and-options-in-hostinger/), [limites du forfait](https://www.hostinger.com/support/6976044-parameters-and-limits-of-hosting-plans-in-hostinger/). Cette option ne remplace pas la recette du nouveau parcours fractionné et peut être indisponible selon le plan.

