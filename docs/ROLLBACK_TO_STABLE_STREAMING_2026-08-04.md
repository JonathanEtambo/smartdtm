# Restauration de l’état stable du streaming — 4 août 2026

## Cause

La dernière intervention avait étendu une correction de donnée à plusieurs composants qui fonctionnaient déjà : validation automatique du manifeste HLS pendant l’enregistrement administratif, modification du heartbeat et de l’expiration du statut, changement de priorité des URL backend, invalidation du cache Flutter, relance supplémentaire du lecteur, migration SQL et scripts heartbeat Windows.

La correction nécessaire était uniquement l’enregistrement manuel de l’URL HLS réelle se terminant par `index.m3u8`.

## Source de restauration

- Commit Git disponible : `53171b1 Premier code`, non utilisé car trop ancien.
- Source principale : instantanés et patchs complets de l’historique local Codex, immédiatement antérieurs au 4 août 2026 à 17:52 UTC.
- Méthode : inversion ciblée des patchs de la dernière intervention et reconstruction depuis les instantanés antérieurs lorsqu’un fichier avait été entièrement réécrit.
- Sauvegarde préalable : `C:\Users\jodzo\StudioProjects\chbpconnect-broken-hls-changes-20260804.zip`.
- Aucune migration et aucune modification de base de données exécutées pendant la restauration.

## Fichiers restaurés

| Chemin | Version restaurée | Modification retirée |
|---|---|---|
| `backend/app/Services/StreamCheckService.php` | instantané antérieur | réécriture du contrôle HLS et gestion des redirections/cookies |
| `backend/app/Controllers/Admin/CrudController.php` | instantané antérieur | validation automatique HLS à la sauvegarde |
| `backend/app/Repositories/AdminRepository.php` | instantané antérieur | enregistrement automatique du diagnostic du flux |
| `backend/app/Validation/AdminValidators.php` | instantané antérieur | obligation automatique d’une URL `.m3u8` |
| `backend/config/config.php` | état antérieur | nouvelles options heartbeat et suffixes HLS |
| `backend/.env.example` | état antérieur | nouvelles variables liées à la régression |
| `backend/public/index.php` | état antérieur | injection du nouveau vérificateur et diagnostic automatique de prévisualisation |
| `backend/app/Services/ChannelStreamingService.php` | instantané antérieur | nouveau calcul du statut et nouvelle logique heartbeat |
| `backend/app/Repositories/ContentRepository.php` | instantané antérieur | nouvelle priorité entre URL de flux |
| `backend/app/Views/admin/channels/preview.php` | instantané antérieur | nouvelle page de diagnostic HLS |
| `backend/tests/run.php` | instantané antérieur | tests ajoutés pour la logique retirée |
| `lib/features/channels/data/channel_repository.dart` | instantané antérieur | cache `v3`; retour au cache `v2` |
| `lib/features/channels/presentation/channel_screens.dart` | état antérieur | relance supplémentaire du lecteur hors ligne |
| `lib/features/video_player/common_video_player.dart` | état antérieur | journal et remplacement supplémentaire associés à l’URL |
| `test/mobile_streaming_integration_test.dart` | état antérieur | référence au cache `v3` |
| `.gitignore` | état antérieur | exclusions propres aux nouveaux scripts |

Fichiers ajoutés pendant la régression puis supprimés :

- `backend/database/migrations/010_fix_chbp_tv_hls_url.sql`
- `scripts/send-heartbeat.ps1`
- `scripts/streaming.env.example`

## Fichiers et fonctionnalités conservés

Les améliorations antérieures validées ont été conservées : récupération dynamique depuis l’API, environnement de production, cache des chaînes et rediffusions, favoris, progression, traductions FR/EN/RU, lecteur commun HLS/MP4, cycle de vie, programmes, rediffusions et corrections responsive de la page chaîne.

## Tests

- `flutter pub get` : réussi
- `flutter gen-l10n` : réussi
- `dart format .` : réussi
- `flutter analyze` : aucune anomalie
- `flutter test` : 59 tests réussis
- Tests d’intégration mobile : 6 réussis
- Lint PHP : 56 fichiers réussis
- Tests PHP : 13 réussis, 0 échec
- Compilation APK debug : réussie
- Endpoints chaînes, détail, programmes, planning et rediffusions : HTTP 200

## État de l’URL

URL HLS retournée par l’API de production :

```text
https://hitting-glossary-sam-alignment.trycloudflare.com/live/TV/index.m3u8
```

Le statut reste `offline`, conformément à la consigne de ne pas le forcer artificiellement.

## APK

- `build/app/outputs/flutter-apk/app-debug.apk`
- `chbp-connect-restored-stable-20260804.apk`

## Limites restantes

- statut offline/heartbeat à traiter plus tard dans une phase séparée ;
- `/api/v1/replays` HTTP 500 à traiter séparément si le problème subsiste ;
- test physique Android encore nécessaire ;
- l’URL Quick Tunnel Cloudflare reste temporaire.

## Verdict

```text
RESTAURATION DE L’ÉTAT STABLE : PASS
```
