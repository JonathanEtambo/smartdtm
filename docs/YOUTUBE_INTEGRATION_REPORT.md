# LosamboConnect — rapport du jalon YouTube 1

22 octobre 2026. Travaux locaux issus du [mandat et audit initial](YOUTUBE_INITIAL_AUDIT.md). Guide : [YOUTUBE_SETUP.md](YOUTUBE_SETUP.md).

## Résultat livré

Module YouTube ajouté dans l'architecture existante : configuration serveur, administration des chaînes, résolution par ID/handle, métadonnées et uploads, découverte hybride des directs, surveillance batch, classification des rediffusions, budget partagé, cache fichier, mutex et CLI. Cinq endpoints publics sont raccordés au routeur PHP. Le mode Flutter YouTube fournit accueil, directs, catalogue recherché/filtré, répertoire des églises, fiches de chaîne et lecture par l'IFrame officielle dans une WebView Flutter.

Le mode est **désactivé par défaut côté Flutter** tant que la base et la recette ne sont pas prêtes. Les variables serveur non définies désactivent les appels sortants et la sync. L'exemple `.env` contient les flags demandés, sans clé. Aucun `.env` réel n'a été modifié, aucune migration MySQL n'a été exécutée, aucun cron ni déploiement n'a été lancé.

## Fichiers créés

| Fichiers | Rôle |
|---|---|
| `backend/database/migrations/012_youtube_integration.sql` | Trois tables additives, FK tenants/chaînes, unicités des IDs et index ; statut `unknown` inclus |
| `backend/app/Services/YouTube/ApiClient.php` | cURL vers origine Google fixe, clé par en-tête, cache, erreurs filtrées, retries |
| `backend/app/Services/YouTube/StateStore.php` | Fichiers privés, mises à jour atomiques sous flock et verrou exclusif de synchronisation |
| `backend/app/Services/YouTube/Quota.php` | Réservation quotidienne par opération, Pacific Time, réserve générale et surveillance |
| `backend/app/Services/YouTube/Normalizer.php` | URL/identifiants, dates, miniatures et classification des états |
| `backend/app/Services/YouTube/SyncService.php` | Enregistrement, ajout de secours, découverte/surveillance, logs |
| `backend/app/Services/YouTube/Module.php` | Assemblage des services dans le backend existant |
| `backend/app/Services/YouTube/AdminAccess.php` | Vérification DB du rôle/statut, portée tenant et CSRF |
| `backend/app/Services/YouTube/YouTubeException.php` | Codes d'erreur contrôlés |
| `backend/app/Repositories/YouTubeRepository.php` | Persistance, sélection principale, catalogue, fraîcheur et supervision |
| `backend/app/Controllers/Admin/YouTubeController.php` | Tableau de bord et actions administratives bornées |
| `backend/app/Controllers/YouTubeApiController.php` | Cinq endpoints demandés, pagination et filtres |
| `backend/app/Views/admin/youtube/index.php`, `error.php` | Formulaires protégés et diagnostics sans secrets |
| `backend/bin/youtube-sync.php` | Quatre actions CLI, codes de sortie et exclusion concurrente |
| `backend/app/Security/UserRolePolicy.php` | Empêche l'escalade tenant_admin → super_admin via le CRUD historique |
| `lib/features/youtube/data/youtube_repository.dart` | Client du backend PHP et fraîcheur des données |
| `lib/features/youtube/presentation/youtube_catalog_screen.dart` | Accueil, directs, rediffusions, filtres, chaînes, états chargement/erreur/vide |
| `lib/features/youtube/presentation/youtube_player_screen.dart` | IFrame officielle, identification de l'application, plein écran, reprise VOD, lien externe |
| `backend/tests/youtube.php`, `test/youtube_test.dart` | Tests déterministes sans API réelle |
| `docs/YOUTUBE_INITIAL_AUDIT.md`, `YOUTUBE_SETUP.md`, ce rapport | Audit préalable, exploitation et bilan |

## Fichiers existants modifiés

- `.gitignore` : état runtime YouTube exclu de Git.
- `backend/config/config.php`, `backend/.env.example` : paramètres serveur et exemple sans secret.
- `backend/public/index.php`, `backend/app/Views/layouts/header.php` : raccordement isolé et entrée de menu.
- `backend/app/Security/Csrf.php` : refus des jetons vides ; `backend/app/Controllers/Admin/CrudController.php` : revalidation du rôle pour la gestion des utilisateurs et contrôle des rôles assignables. Ces deux correctifs empêchent le contournement des droits du nouveau module.
- `lib/core/config/app_config.dart`, `lib/features/home/presentation/screens.dart` : bascule de navigation sous `ENABLE_YOUTUBE`, sans réécrire les lecteurs historiques.
- `pubspec.yaml`, `pubspec.lock` : WebView Flutter, adaptation WKWebView et ouverture externe ; pas de mise à niveau générale des packages existants.
- `ios/Runner.xcodeproj/project.pbxproj`, `macos/Runner.xcodeproj/project.pbxproj` : minima requis par la WebView ; `macos/Runner/DebugProfile.entitlements`, `Release.entitlements` : accès réseau client.
- Enregistreurs générés Linux/macOS/Windows et fichiers CMake associés : mise à jour par Flutter pour les plugins, sans édition manuelle.

## Arbitrages et limites explicites

1. **Mono-église au lancement, données multi-églises.** `church_id` réutilise `tenants.id`. Portée publique configurée à 1 par défaut ; 0 autorise le répertoire des églises configurées. Les chaînes non affectées/inactives restent privées à l'administration.
2. **Découverte non instantanée.** Uploads toutes les 30 minutes, search au plus toutes les 45 minutes par chaîne, lives connus toutes les cinq minutes selon cron proposé. Indexation YouTube, quotas, concurrence et pannes peuvent augmenter ces délais. Ajout manuel de secours disponible.
3. **Deux compartiments de quota.** Défaut 10 000 unités pour les méthodes hors recherche, dont 1 000 de marge, et 80 appels `search.list` par jour dans son compartiment distinct. Le détail et le calcul d'environ 1 505 unités hors recherche plus 64 recherches par jour pour une chaîne sont dans le guide. Les compteurs sont une estimation de ce backend, pas la consommation totale des autres outils partageant éventuellement le projet Google. Le 10 novembre 2026, `search.list` a également été corrigé pour demander `part=snippet`, seul champ admis par sa documentation.
4. **Concurrence mono-hôte.** Verrou/cache/quotas fichiers partagés entre CLI et PHP. Un déploiement multi-hôtes ou un stockage sans flock fiable doit remplacer ce mécanisme par un verrou/quota partagé avant usage. Les tests prouvent l'exclusion de deux handles, pas le fonctionnement d'un cluster.
5. **Disponibilité distincte des erreurs.** Réseau/quota conserve les données ; vieux directs deviennent `unknown`. Fin attestée + vidéo publique traitée = `completed`. Les vidéos non intégrables conservent un lien officiel ; aucune extraction alternative.
6. **Lecteur.** Utilise l'API Google officielle via le plugin Flutter WebView maintenu. Les versions de wrappers IFrame examinées avaient une liaison origine/host peu adaptée à l'identification souhaitée ; aucune de ces dépendances n'est conservée. Le code sépare host YouTube et origine d'application, respecte les contrôles officiels et propose une ouverture externe. Les minima Apple augmentent ; aucune lecture native ni distribution store n'est certifiée par les tests unitaires.
7. **Langue.** Les nouveaux libellés sont en français dans ce jalon ; les catalogues conservent les métadonnées telles que retournées par YouTube. Une traduction des nouveaux libellés anglais/russe reste à prévoir avant annonce d'une interface trilingue complète.
8. **Échelle et rétention.** Lots de 200 connus par chaîne, uploads parcourus progressivement, 50 résultats search par type. Superviser les retards et le volume. Les données non revérifiées depuis 28 jours sortent de l'API ; la purge durable des anciennes métadonnées/fichiers/logs doit être définie avant exploitation prolongée. Ce jalon ne promet pas l'exhaustivité d'un catalogue massif.
9. **Fonctionnalités historiques.** MediaMTX, Node, IPTV, sous-titrage et cache des vidéos hébergées ne sont pas supprimés ni déployés. Le mode YouTube évite leur construction dans les nouveaux écrans ; les anciennes routes restent disponibles. Les autres risques de l'audit historique, notamment l'accès aux MP4 publics, ne sont pas déclarés résolus par cette intégration.

## Validation locale

Les tests métier utilisent SQLite en mémoire et des transports simulés ; aucun appel réel à YouTube, aucune clé de production ni base MySQL du projet n'est nécessaire.

| Commande / contrôle | Résultat |
|---|---|
| `php backend/tests/youtube.php` | 27 tests réussis, 0 échec le 10 novembre 2026 ; inclut le contrat de découverte `part=snippet`, les compartiments de quota distincts et neuf cas REST en sous-processus |
| `php backend/tests/run.php` | 17 tests historiques réussis, 0 échec |
| `php backend/bin/lint.php` | Syntaxe PHP valide sur les fichiers inspectés, nouveaux fichiers compris |
| `flutter --no-version-check analyze --no-pub` | Aucun problème détecté |
| `flutter --no-version-check test --no-pub test/youtube_test.dart test/phase2_test.dart test/local_streaming_test.dart --dart-define=FLUTTER_TEST=true --dart-define=ENABLE_YOUTUBE=true` | 27 tests réussis : 10 nouveaux tests YouTube et 17 tests de régression |
| `git diff --check`, contrôle UTF8 des fichiers modifiés, liens des trois documents YouTube | Pas d'erreur de contenu détectée |
| `flutter --no-version-check build apk --debug --no-pub --dart-define=ENABLE_YOUTUBE=true` | **Échec de téléchargement Gradle**, avant validation de la compilation native : résolution DNS impossible / timeout / réseau inaccessible pour `dl.google.com` et `repo.maven.apache.org`, dont Android Gradle Plugin 8.9.1. Une seconde tentative a progressé puis échoué sur les artefacts 8.12.3 de la dépendance historique `ffmpeg_kit_flutter_new_audio` (timeouts Google Maven) ; sa relance automatique a été interrompue. Aucun APK validé pour ce jalon |

La première exécution du nouveau test HTTP Flutter a révélé un encodage Latin-1 dans sa fixture ; la fixture a été corrigée en JSON UTF8 et la suite repassée. Les avertissements de style du nouveau code ont été corrigés avant l'analyse finale. Les tests réussis ne transforment pas le blocage de compilation Android en validation native.

Recontrôle du 10 novembre 2026 : les 17 tests PHP historiques, les 27 tests YouTube, la syntaxe PHP des fichiers touchés et `git diff --check` ont réussi. `flutter analyze --no-pub` est resté sans sortie pendant plus d'une minute sur cet hôte et a été interrompu. Une invocation directe de `dart analyze` a échoué avant l'analyse : accès refusé lors de la création de `C:\Users\jodzo\AppData\Roaming\.dart-tool`. L'analyse et les tests Flutter du tableau ci-dessus restent les résultats du 22 octobre, sans nouvelle validation Flutter lors de ce recontrôle.

Recontrôle du 11 novembre 2026 : diagnostic d'erreur visible sur `/admin/youtube` uniquement après vérification du rôle actif en base, avec masquage des secrets configurés. `php backend/tests/youtube.php` : 28 tests réussis, 0 échec ; la syntaxe PHP des trois fichiers concernés et `git diff --check` ont réussi. La cause précise de l'erreur sur l'hébergement sera identifiable après déploiement de ces trois fichiers ; aucun accès au journal ou au runtime Hostinger n'était disponible localement.

Activation Flutter du 11 novembre 2026 : `ENABLE_YOUTUBE` vaut désormais `true` par défaut et `ENABLE_EXTERNAL_PUBLIC_CHANNELS` vaut `false`. Le cache historique exclut les chaînes IPTV lorsque le fournisseur est désactivé. Les tests Flutter ciblés YouTube et IPTV ont réussi (16 tests) et `flutter analyze --no-pub` n'a signalé aucun problème. Une lecture publique du backend déployé a retourné une chaîne active, 15 vidéos enregistrées et aucun direct courant ; la découverte future dépend des tâches serveur et des diffusions publiques de YouTube. La lecture réelle sur appareil reste à vérifier après compilation et installation.

Une compilation `flutter build apk --debug --no-pub` a été lancée le 11 novembre. Gradle est resté plus de trois minutes sur `assembleDebug` sans résultat ni message supplémentaire ; l'exécution a été interrompue. Aucun nouvel APK n'est déclaré validé par ce contrôle.

Pour reprendre la compilation, rétablir l'accès DNS/HTTPS aux dépôts Google/Maven puis relancer la commande ci-dessus. Aucun dépôt miroir, contournement TLS ni modification réseau système n'a été introduit. Le build debug n'installe rien sur un appareil et ne lance aucun déploiement.

La recette suivante reste obligatoire avant activation : migration 012 sur copie MySQL isolée, permissions HTTP réelles et FS, clé restreinte et chaînes choisies, test du cron et des limites, lecture Android réelle avec erreurs fournisseur/rotation/reprise, puis Apple si ces cibles sont annoncées. Le défaut de signature Android release avec une clé de développement identifié dans l'audit doit être traité avant une distribution publique.

Les échecs de l'ancienne suite Flutter complète décrits dans `LOSAMBO_MIGRATION_AUDIT.md` ne sont pas réputés corrigés par les nouveaux tests. La validation de ce jalon distingue ses tests ciblés de la recette globale de l'application.
