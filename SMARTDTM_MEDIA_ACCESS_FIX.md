# SmartDTM — partage et téléchargement (30 novembre 2026)

## Constat vérifié

`GET https://live.fermekilo6.com/api/v1/replays?language=fr` a répondu HTTP 200. La vidéo « BISENGO 8 » (ID 9) renvoie `download_allowed=0`, `share_url=null` et une URL MP4 publique. Les deux messages de l'application reflètent ces données. Cette réponse ne prouve pas à elle seule si `SMARTDTM_SHARE_KEY` est vide ou si un fichier PHP ancien reste déployé ; le diagnostic CLI ci-dessous tranche ce point. Le téléchargement chiffré de l'application utilise les routes de distribution protégée, indisponibles quand `SMARTDTM_SECURE_MEDIA=false`.

Autre incident observé : `GET /videos/9` et `GET /playlists/3` répondent HTTP 500 alors que `GET /` et `GET /api/v1/vod-playlists/3/videos` répondent 200. Le `X-Request-ID` d'un essai sur `/videos/9` était `fc098ea1e97a2c73`. Les vues PHP locales passent `php -l`, mais le journal PHP et la présence des fichiers déployés n'ont pas pu être vérifiés : la cause des 500 reste **inconnue**. Ne pas utiliser `/videos/9` comme lien de partage de secours tant que cette erreur persiste.

## Correctifs locaux

- Le formulaire de publication expose enfin la case « Autoriser le téléchargement » et la confirmation des droits correspondants. Avant ce correctif, le contrôleur lisait cette case mais le formulaire ne l'envoyait jamais : les nouvelles vidéos recevaient donc `download_allowed=0`.
- `/admin/replays/{id}/preview` affiche l'état du partage, du mode protégé et de l'autorisation. Un POST protégé par la session d'administration, la permission `replays.manage` et le CSRF permet de changer l'autorisation d'une vidéo existante. L'activation exige une vidéo MP4 publiée, prête, les droits confirmés, un original privé lisible de taille correcte et une confirmation explicite des droits de téléchargement. L'opération est auditée. Elle ne force aucun statut et ne déplace aucun fichier.
- `bin/vod-diagnose.php` affiche `share_key_configured`, `secure_media`, l'état du dossier protégé, `download_allowed` et la présence d'une copie protégée par vidéo, sans révéler la clé.
- Le lien de partage est généré avec une clé valide même si le mode de lecture protégée est encore désactivé. `/v/{code}` et `/api/v1/share/{code}` restent des pointeurs liés au locataire ; ils ne renvoient pas l'URL du MP4.

## Fichiers à déployer

`backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/form.php`, `backend/app/Views/admin/replays/preview.php`, `backend/public/index.php`, `backend/app/Repositories/ContentRepository.php`, `backend/bin/vod-diagnose.php`. Pour un déploiement du partage depuis une version antérieure, inclure aussi `backend/app/Services/ShareLinkService.php` et `backend/app/Views/public/share_landing.php`. Pour examiner les 500, vérifier la présence de `backend/app/Views/public/video.php` et `backend/app/Views/public/playlist.php` sur le serveur ; redéployer les fichiers manquants. Le test local est dans `backend/tests/share_link.php`.

Ne pas remplacer le `.env` de production par `.env.example`. Conserver les autres modifications du dépôt et l'installation Losambo Connect.

## Diagnostic Hostinger, lecture seule

Depuis le dossier backend SmartDTM, qui était `/home/u151793918/domains/live.fermekilo6.com/public_html` dans le dernier diagnostic fourni :

```sh
cd /home/u151793918/domains/live.fermekilo6.com/public_html
php bin/vod-diagnose.php 1
php bin/migrate-protected-mp4.php
```

Lire `checks.media_access.share_key_configured`, `checks.media_access.secure_media`, `checks.recent_media` pour l'ID 9, notamment `download_allowed`, `original_file_exists`, `protected_file_exists`. La seconde commande est un **dry run** ; elle ne copie rien. Ne pas publier le contenu de `.env` ni la clé.

## Activation à faire sur le seul site SmartDTM

1. Sauvegarder la base `u151793918_live`, les MP4 et le `.env` du site SmartDTM. Vérifier que ce site utilise bien l'église ID 1. Aucune commande ci-dessous ne doit être exécutée sur Losambo Connect.
2. Si `share_key_configured=false`, générer une clé avec `php -r 'echo bin2hex(random_bytes(32)), PHP_EOL;'`, la placer dans `SMARTDTM_SHARE_KEY=` du `.env` de **ce site**, sans guillemets ni espaces. Ne jamais publier cette valeur. Conserver la même clé dans les futurs déploiements : la remplacer invalide les liens déjà émis.
3. Après redéploiement, vérifier que `GET /api/v1/replays?language=fr` renvoie un `share_url` HTTPS en `/v/{code}` pour l'ID 9, puis que ce lien renvoie HTTP 200 et affiche la page SmartDTM. La page est une présentation et un lien vers l'application ; elle ne diffuse pas directement le MP4.
   Si `/v/{code}` répond 500, relever son `X-Request-ID` et faire rechercher cet identifiant dans le journal PHP du domaine. Les 500 déjà observés sur `/videos/9` et `/playlists/3` nécessitent la même vérification ; sans ce journal ou l'inventaire des vues déployées, leur cause ne peut pas être attribuée au code local.
4. Ouvrir `/admin/replays/9/preview`, confirmer les droits de téléchargement si vous les détenez, puis choisir « Autoriser le téléchargement ». Vérifier `download_allowed=1` dans l'API. Ne pas changer la valeur directement en SQL.
5. Pour rendre le téléchargement privé utilisable, choisir un `SMARTDTM_VIDEO_PROTECTED_ROOT` hors de la racine Web, accessible à PHP, avec des permissions restrictives. Vérifier le dry run ci-dessus. Après sauvegarde et contrôle des chemins, l'administrateur peut exécuter `php bin/migrate-protected-mp4.php --apply` sur **SmartDTM uniquement**. Cette copie vérifie taille et SHA-256 et ne supprime pas les MP4 publics. Vérifier ensuite `protected_file_exists=true` pour chaque vidéo publique qui doit rester au catalogue. Ne pas activer le mode protégé avant ce contrôle.
6. Quand toutes les copies utiles sont présentes et que le lecteur Web/Flutter et la route d'accès invité sont déployés, définir `SMARTDTM_SECURE_MEDIA=true` dans le `.env` SmartDTM. Vérifier que le catalogue renvoie une URL `/api/v1/media/replays/9/stream`, que `POST /api/v1/media/replays/9/guest-access` avec `{"action":"download"}` réussit, puis qu'un téléchargement invité finit dans « Mes téléchargements ». Les URL MP4 publiques existantes doivent être retirées ou bloquées séparément après validation du nouveau parcours ; la copie ne les retire pas.

## Tests effectués

- PHP syntaxe : contrôleur, formulaires, routeur et diagnostic — réussie.
- `php backend/tests/share_link.php` — réussi, y compris génération d'un lien en mode non protégé.
- `php backend/tests/public_media_views.php` — réussi : les vues locales vidéo, playlist et partage s'affichent avec des données de test ; la vue de partage ne contient pas l'URL MP4. Cela ne confirme pas les fichiers déployés ni la cause des HTTP 500 distants.
- `php backend/tests/member_media_http.php` — réussi avec accès local autorisé : accès invité, Range, droits de téléchargement. Le premier essai était bloqué par les permissions de socket du bac à sable, puis le même test a réussi.
- Production : GET du catalogue (HTTP 200, ID 9 avec `download_allowed=0`, `share_url=null`), GET de l'accueil (200), de l'API playlist (200), des pages vidéo et playlist (500). Aucune modification ni téléchargement de production n'a été effectué. Le partage et le téléchargement réels restent à vérifier après les étapes Hostinger.
