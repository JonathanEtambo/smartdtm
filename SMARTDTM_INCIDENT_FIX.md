# SmartDTM — vérification des incidents de production

26 novembre 2026. **Incident non résolu à distance.** Le dépôt local ne contient ni les lignes MySQL des vidéos 1–4, ni les originaux du serveur, ni les journaux Cron. `live.fermekilo6.com` n'a pas été accessible depuis cet environnement lors de ce contrôle. Aucune commande de production, migration ou modification de statut n'a été exécutée.

## Causes démontrées et limites

- Le code de `/admin/replays` met un upload original en `status=processing`, `encoding_status=pending`. Seul `backend/bin/video-process.php` le traite. Le fait que les ID 2–4 affichent « Processing » ne permet pas de déterminer si le Cron ne démarre pas, si FFmpeg échoue, si les fichiers manquent ou si le déploiement est incomplet. Les valeurs de ces trois lignes restent inconnues.
- Le catalogue ne renvoie que les lignes de **l'église configurée** ayant `status=published`, `encoding_status=ready`, `media_verified_at` et `rights_confirmed_at` renseignés, une date de publication valide et une URL MP4/HLS autorisée. Le simple libellé « Publié » de l'ID 1 ne prouve aucun de ces autres critères. La raison exacte de `data=[]` reste à lire dans sa ligne et dans la configuration active.
- Le code de l'accueil affiche « Configuration de l'église requise » lorsque `SMARTDTM_CHURCH_TENANT_ID` est absent ou vaut `0`. Le diagnostic **local** retourne `configured_church_tenant_id=0` et `DATABASE_NOT_CONFIGURED` ; il ne lit pas la configuration Hostinger. La cause du message sur ce serveur doit être confirmée sur ce serveur.
- Les builds précédents ont été compilés sans les cinq URL. Dans ce mode, l'API principale et l'API VOD sont vides dans Flutter ; cela suffit à expliquer des erreurs de configuration dans ces builds, mais ne prouve pas que ce soit la seule cause des erreurs de l'application installée.
- Le contrôleur d'upload et le worker du dépôt utilisent les trois colonnes de la migration 018. Leur déploiement sur une base sans 018 provoquerait une erreur SQL. Il faut vérifier **la version réellement déployée** avant d'attribuer les ID 2–4 à ce défaut. La migration 018 n'a pas été appliquée ici.

## Hostinger : lecture seule, avant toute intervention

Se connecter par SSH à **l'installation SmartDTM identifiée dans Hostinger**. Remplacer `/chemin/absolu/vers/smartdtm` après avoir vérifié le document root du domaine, le dépôt et la base qui lui sont associés. Ne pas utiliser ces commandes sur Losambo Connect. Garder les secrets hors des sorties partagées.

```sh
cd /chemin/absolu/vers/smartdtm
pwd -P
php -v
php -r '$c=require "backend/bootstrap/app.php"; echo json_encode(["app_url"=>$c["url"],"church_tenant_id"=>$c["church_tenant_id"],"database_dsn"=>preg_replace("/(password|pwd)=[^;]*/i","$1=[REDACTED]",$c["database"]["dsn"]),"private_root"=>$c["vod"]["private_root"],"public_root"=>$c["vod"]["public_root"],"ffmpeg"=>$c["vod"]["ffmpeg_bin"],"ffprobe"=>$c["vod"]["ffprobe_bin"]],JSON_PRETTY_PRINT),PHP_EOL;'
php backend/bin/vod-diagnose.php --list-churches
# Après identification de l'église réelle :
php backend/bin/vod-diagnose.php <ID_EGLISE_CONFIRME>
command -v php; command -v ffmpeg; command -v ffprobe
ffmpeg -version | head -n 1
ffprobe -version | head -n 1
php -r 'echo "proc_open=",function_exists("proc_open")?"yes":"no",PHP_EOL;'
crontab -l
ps -eo pid,user,etimes,args | grep '[v]ideo-process.php'
```

Le script `vod-diagnose.php` est en lecture seule, hormis les appels `-version` à FFmpeg/FFprobe. Relever le chemin et la taille de **chaque** original à partir de `original_storage_key` et de la racine privée retournés par ces commandes. Valider la clé avant de l'insérer dans un chemin : elle doit être de la forme `<tenant>/<AAAA>/<MM>/<40 caractères hexadécimaux>.<mp4|mov|mkv|avi|webm>`.

```sh
stat -- /RACINE_PRIVEE_VALIDEE/CLE_ORIGINALE_VALIDEE
tail -n 50 /RACINE_PRIVEE_VALIDEE/processing.log
```

Le `crontab -l` du compte SSH peut différer du Cron configuré dans le panneau Hostinger. Recueillir aussi dans **Hostinger → Cron Jobs** la commande exacte, sa fréquence, l'utilisateur, le dernier lancement, son code de sortie et ses sorties stderr/journal. Lire le journal PHP correspondant. Ne pas lancer le worker pour un diagnostic en lecture seule : il modifierait une vidéo.

Dans phpMyAdmin ou avec un compte MySQL **en lecture seule sur la base SmartDTM vérifiée**, exécuter séparément :

```sql
SELECT DATABASE() AS active_database, CURRENT_USER() AS mysql_account;
SELECT id, name FROM tenants ORDER BY id;
SELECT id, tenant_id, channel_id, status, encoding_status, encoding_error,
       requested_status, video_type, video_url, original_storage_key,
       original_file_bytes, output_file_bytes, media_verified_at,
       rights_confirmed_at, published_at, available_until, deleted_at, encoded_at
FROM replays WHERE id IN (1,2,3,4) ORDER BY id;
SELECT replay_id, language_code, title FROM replay_translations
WHERE replay_id IN (1,2,3,4) ORDER BY replay_id, language_code;
SELECT COLUMN_NAME FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='replays'
  AND COLUMN_NAME IN ('encoding_queued_at','encoding_started_at','encoding_finished_at')
ORDER BY COLUMN_NAME;
-- Seulement si les trois colonnes ci-dessus existent :
SELECT id, encoding_queued_at, encoding_started_at, encoding_finished_at
FROM replays WHERE id IN (1,2,3,4) ORDER BY id;
SELECT TABLE_NAME, COLUMN_NAME FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA=DATABASE()
  AND TABLE_NAME IN ('tenants','announcements','programs','smartdtm_vod_playlists',
                     'smartdtm_vod_playlist_items','replays','youtube_channels')
ORDER BY TABLE_NAME, ORDINAL_POSITION;
SELECT tenant_id, COUNT(*) AS total FROM announcements GROUP BY tenant_id;
SELECT tenant_id, COUNT(*) AS total FROM programs GROUP BY tenant_id;
SELECT tenant_id, COUNT(*) AS total FROM smartdtm_vod_playlists GROUP BY tenant_id;
SELECT tenant_id, COUNT(*) AS total FROM replays GROUP BY tenant_id;
SELECT church_id, COUNT(*) AS total FROM youtube_channels GROUP BY church_id;
```

Ces lectures permettent de vérifier si les ID 1–4 appartiennent à l'église retenue, si 018 est effectivement absente, si le worker a commencé ou terminé, si l'original existe et pourquoi une ligne est exclue du catalogue. **Aucune valeur de ces lectures n'est connue à ce jour.**

## Église unique et isolation

Comparer la liste `tenants` à l'église qui possède réellement les annonces, programmes, playlists SmartDTM, rediffusions et chaînes YouTube. Confirmer aussi l'identité avec le propriétaire du déploiement ; un ID choisi seulement parce qu'il vaut `1` n'est pas une preuve. Puis renseigner `SMARTDTM_CHURCH_TENANT_ID=<ID_EGLISE_CONFIRME>` dans la configuration **de cette installation SmartDTM**, avec `DB_DATABASE`, `DB_USERNAME` et `DB_PASSWORD` de sa base isolée. Ne pas modifier la base, les sessions ou les comptes Losambo Connect. Refaire `vod-diagnose.php <ID>` et les contrôles HTTP après redémarrage/rechargement PHP si nécessaire.

Le routeur PHP passe le même `tenant` aux informations publiques, annonces, programmes, playlists VOD, rediffusions et accueil. La configuration YouTube reprend `SMARTDTM_CHURCH_TENANT_ID` ; ses chaînes sont reliées par `church_id`. Les anciennes playlists `/api/v1/playlists` sont liées à YouTube ; les playlists VOD sont sous `/api/v1/vod-playlists`. Vérifier les deux routes selon l'écran concerné. Sans ID configuré, les API publiques, sauf `health`, renvoient `CHURCH_NOT_CONFIGURED` (503) dans le code actuel.

## Builds avec cinq URL explicites

Après vérification des routes HTTPS et de la valeur de l'église sur le serveur, depuis PowerShell à la racine du dépôt :

```powershell
$site = 'https://live.fermekilo6.com'
$api = "$site/api/v1"
$youtube = "$site/api/youtube"
& .\scripts\run_windows.ps1 -Build -ApiBaseUrl $api -VodApiBaseUrl $api -VodSiteUrl $site -YoutubeApiBaseUrl $youtube -PlayerOrigin $site
& .\scripts\build_android.ps1 -ApiBaseUrl $api -VodApiBaseUrl $api -VodSiteUrl $site -YoutubeApiBaseUrl $youtube -PlayerOrigin $site
```

Les cinq valeurs correspondent aux routes de ce dépôt ; confirmer que ce domaine sert bien les cinq usages sur l'installation autorisée. `run_windows.ps1` accepte désormais `-Build` pour produire `build/windows/x64/runner/Release/smartdtm.exe`. Sans `-Build`, il lance Windows en développement avec les mêmes cinq valeurs. `build_android.ps1` produit un APK Release. Les deux scripts refusent les URL absentes, non HTTPS ou ayant un suffixe API incorrect. Ne distribuer aucun binaire avant la recette de connexion.

Dans **Paramètres → Connexion SmartDTM**, vérifier les quatre origines affichées et lancer le test : `API /health`, `VOD /replays?per_page=1` et `YouTube /live` doivent retourner HTTP 200. Ce contrôle vérifie la connexion, pas la présence d'une vidéo. Vérifier séparément `GET /api/v1/church-contact`, `/api/v1/announcements`, `/api/v1/vod-playlists`, `/api/v1/programs/upcoming` et `/api/v1/replays?language=fr`, avec le code HTTP, le JSON et `X-Request-ID`. Une liste vide après HTTP 200 est un état de données à examiner, pas une panne réseau.

## Modifications et vérifications locales

**Fichier modifié pendant cet incident :** `scripts/run_windows.ps1` (option `-Build`, réutilisation des validations et des cinq `dart-define`). **Fichier créé :** ce rapport. Aucun module, design, code PHP métier ou migration supplémentaire n'a été modifié. Les autres modifications Git présentes ont été conservées.

- Analyse syntaxique PowerShell de `scripts/run_windows.ps1` : réussie.
- Garde avec cinq URL vides : refus explicite avant lancement de Flutter, conforme au contrôle attendu.
- `git diff --check -- scripts/run_windows.ps1` : aucune erreur d'espacement.
- `php backend/bin/vod-diagnose.php --list-churches` local : `DATABASE_NOT_CONFIGURED`, église `0`. Ceci ne teste pas Hostinger.
- Accès HTTP aux trois routes du domaine depuis cet environnement : indisponible. Aucun statut HTTP actuel n'a été mesuré.
- Aucun nouveau build avec URL de production, aucune lecture MP4 Android/Windows et aucun test Cron réel n'ont été exécutés pendant cet incident.

**Prochaine décision technique :** obtenir les sorties en lecture seule ci-dessus. Si l'original est présent et la ligne `pending`, corriger la commande/le journal Cron prouvé ; si elle est `failed`, traiter son `encoding_error` ; si elle est `ready` mais absente de l'API, examiner ses autres critères et l'ID d'église. N'appliquer 018, ni ne redémarrer le worker, avant d'avoir vérifié la base SmartDTM, les fichiers déployés et le besoin réel de cette migration. Le jalon reste ouvert jusqu'à une vidéo originale effectivement publiée, retournée par l'API et lue dans l'application connectée.

## Mise à jour du 28 novembre 2026 : diagnostic SSH transmis

L'utilisateur a exécuté `php bin/vod-diagnose.php` dans l'installation SmartDTM sur Hostinger et transmis sa sortie. Le PHP CLI se connecte à `u151793918_live`, avec `SMARTDTM_CHURCH_TENANT_ID=1` et le locataire `Eglise DTM`. Les colonnes de la migration 018 sont présentes. Les racines privée et publique CLI existent et sont accessibles en écriture. Les originaux des rediffusions 2 à 8 sont présents et lisibles ; leurs tailles sur disque correspondent aux tailles enregistrées. L'upload de l'ID 8 est donc confirmé sur ce serveur.

Les rediffusions 2 à 8 ont `encoding_status=pending`, `encoding_started_at=NULL` et aucune sortie publiée. Le marqueur de dernier passage du worker est absent (`last_run=null`) dans la racine privée lue par le CLI. Ce constat ne prouve pas à lui seul que le Cron n'a jamais été déclenché : sa commande, son historique et sa sortie restent à recueillir. Le diagnostic CLI lance `ffprobe -version` et `ffmpeg -version` via la configuration actuelle (`ffprobe` et `ffmpeg`) ; les deux retournent `exit_127`. Ces exécutables ne sont donc pas utilisables par ce PHP CLI dans sa configuration actuelle. Il reste à vérifier s'ils existent ailleurs et si le compte d'hébergement les autorise. Ne pas lancer le worker tant que cette disponibilité et sa commande Cron ne sont pas clarifiées.

La table `channels` manque `rights_status` et `deleted_at`, constat séparé susceptible de bloquer les routes de chaînes. Aucune migration n'a été appliquée et aucun statut n'a été forcé. L'ID 1 est marqué `ready/published`, mais son fichier public local est absent et ses indicateurs de droits/vérification/expiration l'excluent du catalogue. Aucun MP4 public, réponse API après traitement ou lecture Web/Flutter n'a été vérifié pendant ce contrôle.
