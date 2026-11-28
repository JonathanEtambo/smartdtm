# SmartDTM — correctif des erreurs API 500

Date : 25 novembre 2026. Portée : dépôt SmartDTM uniquement. Aucun fichier n'a été déployé sur `live.fermekilo6.com` et aucune migration n'a été exécutée sur la base distante.

## 1. Causes démontrées et limites du diagnostic

| Route | Constat | Cause démontrée |
| --- | --- | --- |
| `/api/v1/health` | HTTP 200, `database=true` sur le serveur | La connexion PDO fonctionne pour cette requête ; ce résultat ne valide pas le schéma des chaînes. |
| `/api/v1/replays` | HTTP 500 et avertissements `Undefined array key "language"` | Le routeur et `ContentRepository::language()` lisaient `$_GET['language']` ou `$q['language']` dans la branche vraie d'un ternaire, même quand la clé était absente. Le résultat était un avertissement PHP susceptible de corrompre la réponse JSON. |
| `/api/v1/replays?language=fr` | HTTP 200, `data=[]` | Un catalogue vide est un résultat valide. Le paramètre présent évite le défaut précédent. |
| `/api/v1/channels` et `?language=fr` | HTTP 500, `INTERNAL_ERROR` | **Cause serveur non démontrée.** La route passe par `ChannelStreamingService::publicList()`, pas par `ContentRepository::language()`. Il faut le journal PHP et le schéma réellement installé. Le SQL attend notamment les colonnes introduites par `009_streaming_test_channels.sql` et `011_multichannel_catalog.sql`, ainsi que `categories` et `category_translations`. La présence de ces objets en production n'a pas été vérifiée. |

Les réponses distantes citées ont été lues avant déploiement du correctif. Elles ne prouvent pas que les modifications locales ont réparé le serveur.

## 2. Corrections codées

- `ApiLanguage::resolve()` fournit une langue par défaut quand `language` manque, est mal typé ou n'appartient pas aux langues configurées. `SUPPORTED_LANGUAGES` est normalisé ; la langue par défaut est prise dans cette liste, avec repli sur sa première entrée si nécessaire. Le routeur et le repository utilisent la même logique. La structure JSON des réponses valides reste inchangée.
- La route des chaînes accepte l'absence de `language`, vérifie explicitement le filtre lorsqu'il est fourni, et rend une erreur JSON 422 si sa valeur est invalide. Les autres filtres transmis sous forme de tableaux sont également rejetés en JSON 422.
- Les jointures `channels` → `categories` de la liste et du détail exigent désormais le même `tenant_id`. Une catégorie d'un autre locataire ne peut plus fournir son nom à la chaîne. Ce défaut d'isolation était démontrable dans le SQL local ; il **n'explique pas à lui seul** le HTTP 500 distant.
- Sur les requêtes HTTP, l'affichage des erreurs PHP est désactivé et leur journalisation est activée. Les gestionnaires d'avertissements et d'exceptions sont installés avant le bootstrap afin de couvrir aussi ses échecs. Les avertissements/notices deviennent des exceptions gérées par la réponse JSON. En production, l'enveloppe d'erreur conserve le code `INTERNAL_ERROR` sans révéler message SQL, trace ni chemin local. `Response::json()` remplace les séquences UTF-8 invalides au lieu d'échouer pendant l'encodage. Chaque réponse contient `X-Request-ID`, également inscrit dans le journal de l'exception.
- La session PHP est démarrée uniquement sur `/admin` et ses sous-routes. Le nom du cookie administratif configuré n'a pas été modifié ; les routes API publiques du code corrigé ne créent pas de cookie de session.
- `DB_DSN` est un remplacement facultatif utilisé pour les tests SQLite locaux. Sans cette variable, la connexion MySQL antérieure est conservée.

## 3. Fichiers modifiés pour ce correctif

| Fichier | Rôle |
| --- | --- |
| `backend/public/index.php` | Traitement de langue, validation de la route chaînes, réponse d'erreur et ID de corrélation. |
| `backend/app/Repositories/ContentRepository.php` | Langue par défaut et liste des langues prises en charge. |
| `backend/app/Support/ApiLanguage.php` | Résolution et validation communes de `language`. |
| `backend/app/Services/ChannelStreamingService.php` | Jointure de catégorie limitée au locataire. |
| `backend/app/Support/Response.php` | Encodage JSON tolérant à l'UTF-8 invalide. |
| `backend/app/Support/SessionScope.php`, `backend/bootstrap/app.php` | Session réservée à l'administration. |
| `backend/config/config.php` | Normalisation des langues et DSN facultatif de test. |
| `backend/bin/diagnose-channels.php` | Diagnostic MySQL en lecture seule. |
| `backend/tests/api_500_routes.php`, `backend/tests/http_route_case.php`, `backend/tests/session_scope.php` | Tests des routes et du périmètre de session. |
| `backend/tests/vod_catalog.php`, `backend/tests/vod_playlists.php` | Chargement de l'autoloader nécessaire à la nouvelle classe. |

Les nombreuses autres modifications déjà présentes dans l'arbre Git ont été conservées. Aucun code Flutter, Bible, notes, téléchargement ou paiement n'a été modifié dans ce correctif.

## 4. Tests exécutés

| Commande / contrôle | Résultat |
| --- | --- |
| `php backend/tests/api_500_routes.php` | PASS : routeur réel avec `/health`, `/replays` sans langue, `fr`, `en`, langue non prise en charge, valeur tableau ; `/channels` avec et sans langue, catalogue vide, filtre invalide, isolation des catégories. Réponses JSON sans avertissement. |
| `php backend/tests/session_scope.php` | PASS : requêtes publiques hors session, routes `/admin` en session. |
| `php backend/tests/vod_catalog.php` | PASS : filtrage SQL, pagination, locataire et détail VOD. |
| `php backend/tests/vod_playlists.php` | PASS : publication, associations et isolation des playlists VOD. |
| `php -l` sur les fichiers PHP principaux du correctif | Aucune erreur de syntaxe. |
| `git diff --check` | Code de sortie 0. Git a signalé des conversions LF/CRLF possibles dans des fichiers préexistants. |
| Serveur HTTP PHP local, base SQLite temporaire, `APP_ENV=production`, `APP_DEBUG=true` | `/api/v1/health` : 200 JSON, `X-Request-ID`, aucun `Set-Cookie` ; `/admin/login` : 200 avec cookie administratif ; schéma `channels` volontairement absent : 500 JSON avec `X-Request-ID`, sans cookie public. Cette base incomplète teste la gestion de l'erreur, pas la cause du 500 distant. |

Les tests utilisent une base SQLite temporaire et des données de démonstration locales. Ils ne valident ni le schéma MySQL de production ni un redéploiement réel.

## 5. Configuration et isolation à vérifier avant déploiement

1. Confirmer avec l'hébergeur quel document root, quel fichier `.env`, quel compte MySQL et quelle base sont réellement utilisés par `live.fermekilo6.com`. Le dépôt a `u151793918_live` comme valeur par défaut de `DB_DATABASE`, et phpMyAdmin montre cette base active ; cela **ne prouve pas** qu'elle soit isolée de Losambo Connect. Définir explicitement `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`, `DB_HOST` et `DB_PORT` pour SmartDTM. Ne pas copier les identifiants de Losambo Connect ni modifier ses données.
2. En production : `APP_ENV=production`, `APP_DEBUG=false`, `display_errors=Off`, `display_startup_errors=Off`, `log_errors=On`, et un `error_log` PHP privé accessible en écriture au compte PHP. Ne pas exposer le journal sous `public/`. La configuration du serveur web/PHP doit aussi empêcher l'affichage des erreurs de démarrage avant le script.
3. Le serveur émettait `chbp_admin` sur les API publiques. Le dépôt utilise par défaut `smartdtm_admin` ; il faut vérifier la valeur effective de `SESSION_NAME`, le code effectivement déployé et la configuration PHP (y compris `auto_prepend_file`) avant d'attribuer ce cookie à SmartDTM. Ne pas renommer un cookie administratif actif sans plan de transition, et ne pas effacer les sessions ou comptes existants.
4. Ne pas définir `DB_DSN` sur la production sauf configuration volontaire et documentée. Le remplacement a été ajouté pour les tests locaux.
5. Vérifier en lecture seule l'état des migrations `009` et `011` et les colonnes réellement présentes. Ne lancer aucune migration automatiquement sur `u151793918_live`, surtout si son partage avec Losambo n'est pas écarté.

## 6. Diagnostic serveur précis pour `/channels`

Après autorisation d'accès à l'environnement SmartDTM, utiliser la configuration de **cet** environnement et exécuter depuis le dossier `backend` :

```text
php bin/diagnose-channels.php 1
```

Le script affiche la base MySQL effective, les tables/colonnes manquantes, le nombre de liens de catégories entre locataires et le résultat de la requête de catalogue pour `tenant_id=1`. Il ne modifie aucune donnée et n'affiche pas le mot de passe. Collecter sa sortie, ainsi que :

- l'heure UTC exacte et `X-Request-ID` d'un `GET /api/v1/channels?language=fr&tenant_id=1` en échec ;
- l'entrée correspondante du journal PHP, avec type de l'exception, SQLSTATE, code MySQL et première ligne de pile, **sans** publier les secrets ;
- le résultat en lecture seule de `SHOW CREATE TABLE channels`, `SHOW CREATE TABLE categories`, `SHOW CREATE TABLE category_translations`, et la liste des migrations appliquées ;
- l'identité de la base retournée par `SELECT DATABASE()` avec le compte configuré pour SmartDTM.

Si une colonne ou table manque, préparer une migration additive adaptée **après** vérification de l'isolation de la base et sauvegarde ; le correctif présent n'en applique aucune. Si le schéma est complet, comparer l'erreur SQL et le `tenant_id` avant toute autre correction. Un `data=[]` HTTP 200 est attendu lorsque le locataire n'a aucune chaîne visible et publiée.

## 7. Fichiers à redéployer et recette HTTP

Déployer les fichiers PHP du tableau de la section 3, à l'exception des tests si la politique du serveur les exclut, et le nouveau `ApiLanguage.php`/`SessionScope.php` avec leur autoloader existant. Conserver le `.env` serveur, les fichiers média, les sessions et les comptes. Déployer d'abord sur un environnement SmartDTM autorisé, puis relever le journal d'erreurs.

Refaire, sur cet environnement, les contrôles suivants avec `Accept: application/json` :

| Route | Résultat attendu après déploiement |
| --- | --- |
| `/api/v1/health` | 200, JSON, `database=true`. |
| `/api/v1/replays` | 200, JSON, `data` tableau, éventuellement vide. |
| `/api/v1/replays?language=fr` | 200, JSON, `data` tableau, éventuellement vide. |
| `/api/v1/channels` | 200, JSON, `data` tableau, éventuellement vide, **si le schéma MySQL est complet**. |
| `/api/v1/channels?language=fr` | Même contrat ; en cas de 500, utiliser `X-Request-ID` et le journal. |

Sur chaque réponse publique, vérifier le type `application/json`, l'absence d'avertissement ou chemin PHP dans le corps, la présence de `X-Request-ID` et l'absence de nouveau `Set-Cookie: chbp_admin`. Une erreur persistante doit rester JSON et être diagnostiquée avec le journal. Ne pas déclarer la réparation distante acquise avant ces contrôles. Losambo Connect ne doit recevoir ni code SmartDTM, ni migration, ni changement de configuration ou de sessions.
