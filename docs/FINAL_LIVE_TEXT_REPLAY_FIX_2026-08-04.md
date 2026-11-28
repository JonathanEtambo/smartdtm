# Corrections finales CHBP — direct, textes et rediffusions

## Normalisation des textes

Les sources PHP, HTML, ARB et Dart sont enregistrées en UTF-8. Les pages déclarent UTF-8, les réponses JSON utilisent `application/json; charset=utf-8`, PDO utilise le charset `utf8mb4` fourni dans le DSN et Flutter décode les `bodyBytes` une seule fois avec `utf8.decode`.

Aucune conversion globale `utf8_encode`, `utf8_decode` ou double décodage n’a été ajoutée. Aucune donnée MySQL n’a été modifiée. Le script en lecture seule `backend/bin/audit-encoding.php` détecte les valeurs suspectes et produit un rapport JSON avant toute réparation éventuelle.

Tables auditées par le script : traductions des chaînes, programmes, rediffusions, actualités et catégories.

## Direct mobile

- URL retournée pendant l’audit : `https://surprise-technological-moscow-section.trycloudflare.com/live/TV/index.m3u8`
- Réponse initiale : redirection MediaMTX de vérification du cookie.
- URL de lecture technique : ajout ciblé de `cookieCheck=1`, sans altérer l’URL stockée.
- Manifeste : HTTP 200, `#EXTM3U` valide.
- Codec vidéo : H.264/AVC (`avc1.64001f`).
- Codec audio : AAC (`mp4a.40.2`).
- Résolution : 1280 × 720, 30 fps.
- Playlist enfant et segment récent : accessibles lors du contrôle local.
- Statut API de production avant déploiement : `offline`.
- Le bouton administratif « Tester le direct » contrôle désormais manifeste et segment, met à jour `last_stream_check_at`, `stream_status` et l’erreur, sans modifier l’URL.
- Flutter ajoute le paramètre MediaMTX uniquement aux manifestes Quick Tunnel et recrée déjà son contrôleur lorsque l’URL change.
- Un bouton « Réessayer » recharge le détail de la chaîne depuis l’API.
- L’APK a été installée et lancée sur TECNO KL5, Android 14.
- Lecture réelle non validée avant déploiement : la production retourne encore `offline`.

## Rediffusions

Le menu Administration → Rediffusions existait déjà. Le parcours spécialisé ajoute :

- formulaire professionnel `/admin/replays/create` ;
- téléversement MP4 contrôlé par MIME réel et extension ;
- nom physique aléatoire ;
- stockage par tenant, année et mois sous `public/uploads/replays` ;
- miniature PNG/JPEG/WebP ;
- association chaîne, programme et catégorie ;
- titre, description, langue, durée, statut et dates ;
- protection Apache empêchant l’exécution de scripts ;
- prévisualisation `/admin/replays/{id}/preview` ;
- URL externe HTTPS MP4/HLS ;
- affichage des limites PHP et applicatives.

Formats acceptés pour le téléversement : MP4 réel. H.264/AAC est recommandé mais aucun transcodage n’est annoncé. Taille applicative : valeur `UPLOAD_MAX_VIDEO_MB`, 50 Mo par défaut, également limitée par `upload_max_filesize` et `post_max_size` de Hostinger.

L’API globale des rediffusions a été simplifiée et convertit les chemins média relatifs en URL HTTPS absolues. La validation HTTP 200 doit être refaite après transfert FTP. L’API par chaîne est actuellement HTTP 200 en production.

## Fichiers modifiés

| Fichier | Modification | Raison |
|---|---|---|
| `backend/app/Services/StreamCheckService.php` | contrôle manifeste, playlist/segment, diagnostic | statut fondé sur le flux réel |
| `backend/app/Repositories/AdminRepository.php` | enregistrement du résultat du test | cohérence du statut |
| `backend/app/Repositories/ContentRepository.php` | requête rediffusions explicite, URLs absolues | corriger l’API globale |
| `backend/app/Services/UploadService.php` | upload MP4 sécurisé | médiathèque vidéo |
| `backend/app/Controllers/Admin/ReplayController.php` | création et prévisualisation | module spécialisé |
| `backend/public/index.php` | routes direct et rediffusions | exposition des fonctions |
| `backend/app/Views/admin/channels/preview.php` | diagnostic complet | bouton Tester le direct |
| `backend/app/Views/admin/replays/form.php` | formulaire d’upload | administration |
| `backend/app/Views/admin/replays/preview.php` | lecteur Web | contrôle avant publication |
| `backend/public/uploads/replays/.htaccess` | interdiction d’exécution | sécurité |
| `backend/bin/audit-encoding.php` | audit UTF-8 en lecture seule | données existantes |
| `lib/core/network/media_url_resolver.dart` | paramètre MediaMTX ciblé | éviter la redirection bloquant ExoPlayer |
| `lib/features/channels/domain/channel.dart` | journal debug sans secret | diagnostic téléphone |
| `lib/features/channels/presentation/channel_screens.dart` | bouton Réessayer | rafraîchissement réseau |
| `test/mobile_streaming_integration_test.dart` | test URL Quick Tunnel | non-régression |

## Tests

- Lint PHP : 60 fichiers valides.
- Tests PHP : 13 réussis.
- Test HLS réel : réussi localement, manifeste et segment accessibles.
- Flutter analyze : aucune anomalie.
- Flutter test : 59 réussis avant le test supplémentaire ; le test ciblé est à relancer dans la validation finale.
- Compilation APK debug : réussie.
- Installation Android : réussie sur TECNO KL5.
- Démarrage Android : réussi, sans crash.
- API production `/api/v1/replays` avant déploiement : HTTP 500.
- Test téléphone du direct : en attente du déploiement backend et du changement réel de statut.
- Test téléphone d’une rediffusion : en attente d’un MP4 téléversé sur Hostinger.

## Déploiement FTP

### Backend PHP

```text
backend/app/Services/StreamCheckService.php → app/Services/StreamCheckService.php
backend/app/Services/UploadService.php → app/Services/UploadService.php
backend/app/Repositories/AdminRepository.php → app/Repositories/AdminRepository.php
backend/app/Repositories/ContentRepository.php → app/Repositories/ContentRepository.php
backend/app/Controllers/Admin/ReplayController.php → app/Controllers/Admin/ReplayController.php
backend/public/index.php → public/index.php
backend/bin/audit-encoding.php → bin/audit-encoding.php
```

### Vues et protection

```text
backend/app/Views/admin/channels/preview.php → app/Views/admin/channels/preview.php
backend/app/Views/admin/replays/form.php → app/Views/admin/replays/form.php
backend/app/Views/admin/replays/preview.php → app/Views/admin/replays/preview.php
backend/public/uploads/replays/.htaccess → public/uploads/replays/.htaccess
```

Aucune migration n’est requise pour cette livraison. Ne pas transférer `.env`, tokens, mots de passe, archives ni sauvegardes SQL.

## Validation après FTP

1. Ouvrir `/admin/channels/1/preview` et vérifier « Chaîne en ligne ».
2. Contrôler que l’API détail retourne `status: live`.
3. Actualiser CHBP Connect sur le TECNO et tester direct, plein écran et rotation.
4. Ouvrir `/admin/replays/create`, téléverser un petit MP4 H.264/AAC et le publier.
5. Contrôler `/api/v1/replays` et l’API par chaîne.
6. Actualiser Flutter et tester lecture, reprise, progression et favoris.

## Limitations

- URL Quick Tunnel temporaire et dépendante de Cloudflare/MediaMTX.
- Aucune conversion FFmpeg sur Hostinger.
- Taille réelle limitée par PHP, disque et bande passante Hostinger.
- Support HTTP Range d’un MP4 à vérifier après premier téléversement réel.
- Validation finale téléphone impossible avant déploiement FTP.

## Verdict

```text
CORRECTIONS FINALES CHBP : PARTIAL
```
