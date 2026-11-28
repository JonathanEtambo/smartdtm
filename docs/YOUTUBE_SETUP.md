# LosamboConnect — configuration du jalon YouTube 1

22 octobre 2026. Implémentation préparée localement ; aucune migration ni configuration de production n'a été appliquée. Lire aussi le [rapport d'intégration](YOUTUBE_INTEGRATION_REPORT.md) et [l'audit initial](YOUTUBE_INITIAL_AUDIT.md).

## 1. Fonctionnement

OBS publie chez YouTube. PHP découvre les vidéos publiques des chaînes administrées, surveille les directs connus et conserve leurs métadonnées dans MySQL. Flutter interroge uniquement PHP pour ce catalogue. La lecture charge l'IFrame officiel YouTube, avec ses contrôles et restrictions. Aucun flux vidéo n'est extrait, téléchargé par l'application ou ajouté à son cache local.

Le module est distinct de `/api/v1` et des rediffusions historiques : ne pas copier les vidéos YouTube dans `replays`, au risque de créer des doublons et d'envoyer une page YouTube au lecteur MP4. `youtube_videos.youtube_video_id` conserve la même ligne pendant upcoming → live → completed.

## 2. Prérequis

- PHP 8.1+ pour les constructions du dépôt ; environnement vérifié localement : PHP 8.3.31. Extensions PDO MySQL, cURL, JSON, mbstring, OpenSSL ; CA TLS système valide. PDO SQLite uniquement pour les tests isolés.
- Base MySQL contenant les migrations 001–011. La migration 012 reste à vérifier sur une copie MySQL jetable de la base cible ; les tests métier SQLite ne valident pas le DDL MySQL.
- Un unique hôte applicatif, avec répertoire `backend/storage/youtube` privé et inscriptible par le même utilisateur système pour HTTP et CLI. DocumentRoot = `backend/public`. Ne jamais servir le dossier `storage` publiquement.
- Planificateur cron et processus CLI PHP disponibles. Pas de Redis, Node, serveur de streaming ni Composer requis pour ce module.
- Flutter 3.32.7 / Dart 3.8.1 utilisés pour l'analyse et les tests locaux. Dépendances épinglées compatibles avec la résolution locale : `webview_flutter` 4.13.1, `webview_flutter_wkwebview` 3.23.0 et `url_launcher` 6.3.2. Le lecteur applicatif raccorde l'API Google officielle au plugin Flutter maintenu ; ce n'est pas un SDK Flutter édité par YouTube. [Plugin WebView officiel Flutter](https://pub.dev/packages/webview_flutter/versions/4.13.1).

Le nouveau plugin implique Android 24+, iOS 13+ et macOS 10.15+. Android était déjà à 24 ; les cibles Xcode sont ajustées à 13 et 10.15 et l'entitlement réseau client macOS est ajouté. La lecture réelle iOS/macOS n'a pas été testée sur cet hôte Windows. Windows/Linux/web ouvrent le lien officiel externe ; aucune WebView native n'y est instanciée par ce module. La compilation web globale du projet reste un sujet distinct en présence des imports historiques `dart:io`/FFI.

## 3. Migration et activation contrôlée

Les commandes de cette section sont des instructions pour l'opérateur, elles n'ont pas été exécutées pendant le développement.

1. Créer une sauvegarde restaurable, et une base de recette séparée. Vérifier l'état réel de 001–011 et les clés `schema_migrations`. Les anciens scripts de statut peuvent créer cette table : ne pas les considérer comme strictement en lecture seule.
2. Relire `backend/database/migrations/012_youtube_integration.sql`. Elle ajoute `youtube_channels`, `youtube_videos`, `youtube_sync_logs`, clés étrangères et index, sans modifier ni supprimer de table existante. `church_id` référence `tenants.id` ; une affectation nulle reste non publique. Le statut `unknown` est inclus en plus des cinq états de la demande initiale, conformément aux exigences de surveillance.
3. Tester cette migration dans la base isolée, y compris répétition via le journal du runner, accents UTF8mb4, unicités et FK. Le runner existant applique **toutes** les migrations manquantes, sans transaction DDL globale. Ne pas l'exécuter sans avoir vérifié la liste complète. En cas de DDL partiel, réparer explicitement l'état de recette avant relance ; la migration n'utilise pas `IF NOT EXISTS` pour masquer des schémas divergents.
4. Déployer le code backend et la migration uniquement dans une fenêtre validée, puis configurer la clé et le cron.
5. Une nouvelle compilation Flutter ouvre le catalogue YouTube dans la navigation principale ; les anciens écrans IPTV et leurs flags de compilation ne sont plus reliés à ce parcours. En cas de retour applicatif, utiliser la version précédente validée. Conserver les nouvelles tables ; aucun rollback destructif n'est nécessaire.

Commande du runner à utiliser seulement après les vérifications ci-dessus, dans l'environnement voulu :

```sh
php backend/bin/migrate.php
```

## 4. Configuration serveur

Copier les noms depuis `backend/.env.example` ; saisir la vraie clé uniquement dans l'environnement privé du serveur. Ne pas transmettre de clé en argument CLI ni dans une URL de diagnostic. Restreindre la clé à YouTube Data API v3 et, si possible, aux IP sortantes du backend. Ne pas utiliser une restriction de clé navigateur pour une clé backend.

```dotenv
YOUTUBE_API_KEY=
YOUTUBE_API_ENABLED=true
YOUTUBE_SYNC_ENABLED=true
YOUTUBE_SEARCH_DAILY_LIMIT=80
YOUTUBE_CACHE_TTL=300
YOUTUBE_DAILY_BUDGET=10000
YOUTUBE_QUOTA_RESERVE=1000
YOUTUBE_PUBLIC_TENANT_ID=1
```

Sans variables, le code garde les appels API et la synchronisation désactivés. `API_ENABLED=false` interdit tout nouvel appel mais laisse lire le catalogue en DB avec un indicateur dégradé. `SYNC_ENABLED=false` arrête les synchronisations ; l'enregistrement/résolution d'une chaîne et le test de connexion restent des opérations administratives sous `API_ENABLED`.

`YOUTUBE_PUBLIC_TENANT_ID=1` borne le catalogue public à l'église 1. Une valeur `0` ouvre le répertoire multi-églises des chaînes actives et affectées ; `church_id` devient alors un filtre de consultation. Les chaînes non affectées et inactives restent exclues. Un tenant admin peut gérer seulement ses chaînes ; le super admin peut les affecter à un tenant existant. Aucun nouveau système de comptes fidèles n'est créé.

`cache_ttl` est borné entre 30 et 3 600 secondes. Le cron proposé utilise 300 secondes. Si ce délai est augmenté au-delà de la fenêtre de fraîcheur des directs (600 secondes), une source pourra être marquée incertaine même quand le cron fonctionne : conserver 300 pour ce jalon.

## 5. Administration

Ouvrir `/admin/youtube` depuis le menu, avec un compte actif `tenant_admin` ou `super_admin`. La lecture et chaque mutation revalident le rôle/statut en DB. Les autres rôles sont refusés ; le jeton CSRF non vide est obligatoire pour les POST.

1. Tester la connexion. Ce test demande une ressource publique Google connue et coûte au plus un appel hors retries ; limite globale 3 tests / 5 minutes et limite de 10 actions / minute par administrateur. Aucun détail transport ni clé n'est affiché.
2. Saisir un identifiant `UC` de 24 caractères, `/channel/UC…`, `/@nom`, `/@nom/videos` ou un handle `@nom`. Les métadonnées et la playlist uploads viennent de `channels.list`. Pour une ancienne URL `/c/…` ou ambiguë, le formulaire demande de confirmer et saisir l'identifiant canonique : aucune résolution approximative par recherche.
3. Affecter l'église, cocher l'activation et, si nécessaire, la chaîne principale. Un mutex partagé protège les mutations ; une transaction garantit le changement de principale sur cet hôte. La contrainte globale d'unicité de l'ID YouTube empêche d'affecter implicitement la même chaîne à deux églises ; le super admin doit faire une réaffectation explicite.
4. Synchroniser les vidéos, puis les directs. Les actions HTTP sont bornées à une chaîne ; le cron traite toutes les chaînes actives et affectées.
5. Pour un direct manqué, ajouter son URL ou son ID dans « Vidéo de secours ». `videos.list` doit confirmer que la vidéo appartient à la chaîne sélectionnée. Les vidéos privées/manquantes ne deviennent pas des contenus publics lisibles.

Le tableau affiche chaînes actives/inactives, directs confirmés, quota estimé global du projet, dates UTC, logs et codes d'erreur. Les journaux de synchronisation sont limités à l'église de l'administrateur ; le quota du projet est commun à tous.

Codes principaux : `CHANNEL_FORMAT_REQUIRES_CONFIRMATION`, `CHANNEL_NOT_FOUND`, `CHANNEL_ALREADY_ASSIGNED`, `VIDEO_CHANNEL_MISMATCH`, `API_NOT_CONFIGURED`, `API_ACCESS_DENIED`, `QUOTA_EXHAUSTED`, `DISCOVERY_QUOTA_EXHAUSTED`, `API_BACKOFF`, `SYNC_BUSY`, `NETWORK_UNAVAILABLE`. Un code d'accès API ne dévoile pas la réponse brute de Google.

## 6. Synchronisation et cron

```sh
php backend/bin/youtube-sync.php sync:channels
php backend/bin/youtube-sync.php sync:videos
php backend/bin/youtube-sync.php sync:live
php backend/bin/youtube-sync.php sync:status
php backend/bin/youtube-sync.php diagnose:live 1 # diagnostic ponctuel de la chaîne locale 1, une recherche LIVE maximum
```

| Action | Travail |
|---|---|
| `sync:channels` | Actualise nom, description, logo, playlist uploads des chaînes actives |
| `sync:videos` | Page la plus récente des uploads + une page historique via curseur persistant, puis détails par lots de 50 |
| `sync:live` | Surveille jusqu'à 200 vidéos connues, en donnant priorité aux directs puis aux programmations avant les états inconnus ; découverte live/upcoming au plus toutes les 45 minutes par chaîne |
| `sync:status` | Actualise les 200 vidéos les moins récemment vérifiées par chaîne, y compris vidéos devenues indisponibles |

Exemple pour **une première église**, chemins à adapter, avec minutes décalées pour limiter les collisions :

```cron
2 3 * * * /usr/bin/php /srv/losamboconnect/backend/bin/youtube-sync.php sync:channels >> /var/log/losambo-youtube.log 2>&1
1,31 * * * * /usr/bin/php /srv/losamboconnect/backend/bin/youtube-sync.php sync:videos >> /var/log/losambo-youtube.log 2>&1
*/5 * * * * /usr/bin/php /srv/losamboconnect/backend/bin/youtube-sync.php sync:live >> /var/log/losambo-youtube.log 2>&1
3 * * * * /usr/bin/php /srv/losamboconnect/backend/bin/youtube-sync.php sync:status >> /var/log/losambo-youtube.log 2>&1
```

La commande quitte avec 0 en cas de succès, 1 si un contrôle échoue ou si le mutex est occupé, 2 pour une action invalide. Un processus arrêté libère le verrou OS ; un log sans `ended_at` signale un arrêt ou une opération encore en cours. Aucune attente infinie de mutex. Les répétitions actualisent les lignes existantes.

Les plafonds bornent les appels et la durée : une playlist volumineuse est parcourue progressivement ; la découverte search lit au plus 50 résultats par type et ne garantit pas l'exhaustivité d'une chaîne qui aurait plus de 50 événements simultanés. Un token de pagination invalidé par YouTube nécessite actuellement une réinitialisation opérateur du curseur en recette avant reprise ; ne pas promettre l'import instantané de tout l'historique.

Les GET Flutter n'appellent jamais Google. Les écrans visibles consultent PHP toutes les 60 secondes pour l'accueil/direct ; arrêt du polling en arrière-plan ou onglet masqué. Le serveur conserve le dernier état connu, mais une observation de direct âgée de plus de 600 secondes devient `unknown`, avec `stale=true` et `last_known_broadcast_type`. Une panne réseau ne classe jamais un direct comme terminé.

## 7. Budget et échecs

La documentation Google consultée le 10 novembre 2026 décrit 100 appels `search.list` par jour dans un compartiment séparé, plus 10 000 unités pour les autres méthodes. Le code suit ces deux budgets séparément et limite la recherche à 80 appels par défaut. Vérifier les limites réelles du projet dans la console Google Cloud. [Quota officiel](https://developers.google.com/youtube/v3/determine_quota_cost), [search.list](https://developers.google.com/youtube/v3/docs/search/list).

- Budget général utilisable par défaut : 10 000 − 1 000 = 9 000 unités estimées pour les méthodes hors recherche.
- Budget de recherche indépendant : 80 appels maximum par jour, laissant 20 appels de marge sous la limite standard de 100.
- Réservation atomique **avant** chaque tentative, y compris retries et test de connexion ; tous les comptes et commandes partagent le même compteur quotidien. Un cache hit ne fait pas d'appel et ne consomme pas de quota estimé.
- Journée selon `America/Los_Angeles`, changements d'heure inclus. Ne pas effacer les fichiers de quota pour « débloquer » une journée.
- 429/5xx/réseau : au maximum trois tentatives avec délais exponentiels 1 puis 2 secondes + jitter, en respectant `Retry-After`. Un délai serveur supérieur à quatre secondes ouvre directement une période de backoff persistante au lieu de bloquer une requête web. Une erreur quota bloque le compartiment concerné jusqu'au jour suivant ; le catalogue DB reste servi.

Exemple majorant hors retries pour une chaîne, 200 vidéos connues à surveiller et le cron ci-dessus : 64 appels search dans leur compartiment ; surveillance 288 × 4 = 1 152 unités ; découverte uploads 48 × 4 = 192 ; contrôle catalogue 24 × 4 = 96 ; détails de search 32 × 2 = 64 ; chaîne quotidienne = 1. Total ≈ **1 505 unités hors recherche et 64 appels search/jour**. Le cache et les chaînes plus petites réduisent cette charge. Les actions manuelles et reprises s'ajoutent. Ce n'est ni une mesure de consommation réelle ni une garantie pour plusieurs églises.

Pour plusieurs églises, recalculer les intervalles et la réserve. Le plafond est global, donc des découvertes pourront être différées. La surveillance connue ne doit pas être confondue avec une garantie de découverte immédiate : compter jusqu'à 45 minutes plus la latence/indexation YouTube pour un nouveau live découvert par recherche ; l'import manuel est le secours. Un live déjà connu est normalement revérifié au prochain cycle de cinq minutes, sans engagement de disponibilité absolue.

## 8. Contrat API

| GET | Résultat |
|---|---|
| `/api/youtube/channels` | Chaînes publiques configurées, principale d'abord |
| `/api/youtube/live` | Directs `live` récents uniquement ; les événements programmés restent dans `videos?type=upcoming` |
| `/api/youtube/videos` | Vidéos publiques traitées et directs terminés confirmés |
| `/api/youtube/videos/{id}` | Détail ; `id` est l'identifiant **local numérique**, distinct de l'ID YouTube |
| `/api/youtube/channels/{id}/videos` | Catalogue de la chaîne locale active et visible |

Paramètres : `page` (1–10 000), `per_page` (1–50), `q` (recherche titre/description), `channel_id`, `church_id` quand autorisé, `type=replays|live|upcoming` pour les vidéos. Les listes répondent `data: []` si vides, sans erreur fictive. Un détail absent donne 404, un paramètre invalide 422, une méthode non GET 405, une base/module indisponible 503. L'enveloppe existante `success,data,meta,error` est conservée.

`meta` contient pagination, `has_more`, fraîcheur, activation API/sync et `sync_state=empty|pending|ready|degraded`. Dates des vidéos : ISO 8601 UTC. Le catalogue n'inclut pas les observations de vidéos âgées de plus de 28 jours. Les métadonnées brutes en DB et fichiers doivent faire l'objet d'une politique de purge/rétention opératoire avant une exploitation durable ; la réactualisation horaire ne suffit pas si la base croît au-delà de la capacité des lots.

Ne pas considérer `is_embeddable=true` comme une preuve universelle de lecture : région, âge, compte et appareil peuvent encore provoquer un refus. Le client propose toujours le lien officiel et ne contourne aucune restriction.

## 9. Activation Flutter et recette réelle

Exemple de compilation/recette, à exécuter avec l'URL **de recette** choisie :

```sh
flutter run --dart-define=YOUTUBE_API_BASE_URL=https://recette.example.org/api/youtube
```

Sans `YOUTUBE_API_BASE_URL`, le module dérive `/api/youtube` depuis la base historique finissant par `/api/v1`. Aucun paramètre de clé Google côté Flutter. La navigation principale est Accueil, Directs, Vidéos, Chaînes, Paramètres et utilise le seul catalogue YouTube. Une nouvelle compilation Windows ou Android est nécessaire pour voir la migration dans l'application installée. Les anciens composants restent dans le dépôt ; les entrées IPTV mises en cache ne réapparaissent pas quand leur fournisseur est désactivé.

Le lecteur démarre après action utilisateur. Il utilise le host YouTube officiel et une origine d'identification basée sur l'application/bundle existant ; contrôles, événements et erreurs proviennent de l'IFrame API. La reprise stocke uniquement une position numérique toutes les cinq secondes pour les VOD, jamais les octets vidéo. Le plein écran conserve le contrôleur et restaure la politique d'orientation générale à la sortie. Les applications/systèmes qui imposent leur orientation peuvent limiter la rotation. [API IFrame](https://developers.google.com/youtube/iframe_api_reference), [identification du client](https://developers.google.com/youtube/terms/required-minimum-functionality).

Avant annonce de compatibilité : tester un vrai compte et une chaîne autorisée, live programmé puis actif puis terminé, vidéo non intégrable, erreur 153, perte/reprise réseau, liens du lecteur, plein écran/rotation/retour, reprise VOD, verrouillage écran, ouverture externe. Tester les cibles Apple depuis macOS. Vérifier que le serveur ne renvoie aucune clé, que les logs sont privés et que deux synchronisations concurrentes ne dépassent pas le budget.

## 10. Tests sans trafic YouTube

Si `/admin/youtube` affiche `YOUTUBE_SCHEMA_MISSING`, contrôler dans la base réellement utilisée par le sous-domaine que `youtube_channels`, `youtube_videos` et `youtube_sync_logs` existent et que `012_youtube_integration.sql` a été appliquée. `YOUTUBE_CONFIG_MISSING` signifie que `backend/config/config.php` déployé ne contient pas la section YouTube. Pour `YOUTUBE_UNAVAILABLE`, la page d'erreur affiche désormais le type, le message masquant les secrets configurés, le fichier et la ligne, uniquement après vérification du compte administrateur. Les mêmes métadonnées sans message restent dans le journal PHP. Déployer ensemble `public/index.php`, `app/Services/YouTube/AdminDiagnostic.php` et `app/Views/admin/youtube/error.php`. Ne pas partager le `.env`. Le runner `bin/migrate.php` applique toutes les migrations en attente : vérifier son périmètre avant de l'exécuter sur la base de production.

```sh
php backend/tests/youtube.php
php backend/tests/run.php
php backend/bin/lint.php
flutter --no-version-check analyze --no-pub
flutter --no-version-check test --no-pub test/youtube_test.dart test/phase2_test.dart test/local_streaming_test.dart --dart-define=FLUTTER_TEST=true
```

Les tests YouTube PHP ne chargent pas `.env`, utilisent des fixtures SQLite en mémoire et injectent exclusivement un transport simulé. Les contrôleurs REST sont exécutés en sous-processus PHP avec fixtures, sans serveur HTTP ni connexion MySQL. Les tests Flutter utilisent `MockClient`/repository factice, ne lancent pas la WebView et ne contactent pas YouTube. Ne pas lancer `backend/tests/integration.php` contre l'environnement courant pour valider ce jalon : il charge la configuration réelle du dépôt.
