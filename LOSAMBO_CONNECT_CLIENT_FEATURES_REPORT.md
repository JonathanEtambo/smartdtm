# Losambo Connect — Jalon 4 : fonctionnalités pour les églises

## Audit initial et architecture

L'application Flutter possédait cinq onglets (Accueil, Direct, Vidéo, Bible, Paramètre), un catalogue YouTube fourni par PHP et un lecteur existant. L'accueil montrait plusieurs sections vidéo. Le backend disposait déjà de `tenants`, de l'administration des actualités, du contrôle des rôles, de CSRF, de `UploadService`, du filtrage des vidéos YouTube, de PDO et des migrations numérotées. Aucune configuration de prestataire de paiement n'a été trouvée.

Le jalon réutilise le tenant existant comme identité de l'église et les lignes `youtube_videos` pour les collections. Les nouvelles données sont séparées des bases SQLite Bible et Notes. Les routes publiques ne retournent que des annonces actives, des playlists publiées, des coordonnées et des méthodes de versement vérifiées. Les demandes de prière et les contributions ne sont consultables que dans l'administration, avec revalidation du rôle actif en base.

## Accueil et annonces

L'accueil conserve les directs et le lecteur existants. Il montre désormais la bannière d'annonces, le direct réel ou son état vide, trois actions rapides, les playlists, puis trois vidéos récentes et au plus deux cartes de chaînes. Si plusieurs églises sont présentes, un sélecteur indique à quelle église correspondent les annonces et services. Le carrousel ne s'affiche pas quand la liste est vide, avance toutes les six secondes quand plusieurs annonces existent, propose des flèches, suspend temporairement l'avance après une action manuelle ou un glissement et respecte la réduction des animations.

`/admin/client/announcements` permet aux rôles autorisés de créer, modifier, publier, désactiver et supprimer. Les champs comprennent titre, description, catégorie libre, image facultative, début et fin UTC, ordre et action HTTPS ou chemin interne `/videos/{id}` / `/playlists/{id}`. L'upload réutilise `UploadService` : types PNG/JPEG/WebP vérifiés, limite configurée, nom aléatoire, chemin associé au tenant. L'API ne publie pas les brouillons ni les annonces expirées.

## Playlists

Le mode livré est **la collection interne** administrée à `/admin/client/playlists`. L'administrateur choisit parmi les vidéos publiques et intégrables déjà synchronisées pour son église ; la table de liaison garde les identifiants existants sans copier ni télécharger les vidéos. L'accueil présente un aperçu horizontal, l'onglet Vidéo donne accès aux playlists et une playlist ouvre le lecteur YouTube existant. Les vidéos devenues non intégrables, indisponibles, appartenant à une autre église ou non vérifiées depuis 28 jours sont exclues de la liste publique. L'import automatique des playlists officielles YouTube n'est pas activé dans ce jalon ; il nécessite une synchronisation côté PHP et un budget de quota validé.

## Contact et demandes de prière

`/admin/client/contact` enregistre l'adresse, le téléphone, l'e-mail, les horaires et le site HTTPS officiels. L'application n'affiche que les valeurs présentes et propose copie, appel, e-mail, site et recherche d'itinéraire. Le nom provient du tenant ; le numéro de support FraiseTech des Paramètres n'est pas réutilisé comme numéro de l'église.

Le formulaire de prière accepte un sujet facultatif, un message obligatoire, des coordonnées facultatives et le mode anonyme. Il transmet en HTTPS, valide côté Flutter et PHP, limite les envois à trois par heure et par adresse IP/église, refuse les corps trop volumineux et inclut un champ piège contre les robots. Le succès signifie uniquement que la demande a été reçue. Les rôles `tenant_admin` et `super_admin` peuvent consulter, filtrer par état, changer l'état et supprimer dans `/admin/client/prayers`. Les textes de prière ne sont pas inscrits dans le journal d'audit : seules les actions et identifiants y figurent. `bin/purge-prayer-requests.php` supprime les demandes dépassant 90 jours par défaut, avec `PRAYER_RETENTION_DAYS` borné de 30 à 365 jours. Ce script doit être planifié côté serveur.

## Dons et offrandes

`/admin/client/methods` permet à un administrateur d'enregistrer des instructions de versement et de les marquer explicitement vérifiées et actives. Seules ces méthodes sont visibles dans l'application, avec le nom réel de l'église et la devise. L'administration des contributions propose consultation, filtres et export CSV. La table de transactions est prête pour un futur prestataire, avec référence unique et états `pending`, `processing`, `paid`, `failed`, `cancelled`.

**État réel du paiement : désactivé.** Aucun prestataire, contrat marchand, identifiant ni numéro de paiement confirmé n'est disponible dans le projet. L'API indique `payment_enabled=false`. L'application n'affiche aucun bouton de paiement intégré, ne crée aucune transaction, n'envoie aucun fonds et ne peut pas confirmer un paiement. La création d'intentions, les webhooks signés, l'idempotence et les essais avec le prestataire restent à réaliser après choix et validation de celui-ci.

## Base, API et fichiers

Migration additive : `backend/database/migrations/013_client_features.sql` crée `announcements`, `video_playlists`, `video_playlist_items`, `church_contacts`, `prayer_requests`, `donation_methods` et `donation_transactions`. Le rollback manuel `backend/database/rollbacks/013_client_features.sql` supprime ces tables **et leurs données** ; il est destiné à la recette, après sauvegarde, jamais à être appliqué automatiquement en production.

Routes publiques :

| Méthode | Route | Résultat |
| --- | --- | --- |
| GET | `/api/v1/announcements` | Annonces actives |
| GET | `/api/v1/playlists` | Playlists publiées et comptages |
| GET | `/api/v1/playlists/{id}/videos` | Vidéos encore disponibles |
| GET | `/api/v1/church-contact` | Coordonnées de l'église |
| GET | `/api/v1/donation-methods` | Méthodes vérifiées, paiement désactivé |
| POST | `/api/v1/prayer-requests` | Accusé de réception, sans lecture publique |

Toutes les routes publiques utilisent le `tenant_id` des conventions actuelles. Les pages `/admin/client/...` contrôlent l'authentification, le rôle actif en base, le tenant et CSRF sur les mutations. Les fichiers PHP ajoutés sont `ClientFeaturesController.php`, `ClientFeaturesRepository.php`, `Views/admin/client/index.php`, le script de purge, la migration, le rollback et le test PHP. Les fichiers Flutter ajoutés sont `client_features_repository.dart` et `client_features_screens.dart`; `youtube_catalog_screen.dart` relie l'accueil et l'onglet Vidéo. Le routeur PHP, le menu admin, les permissions et `.env.example` reçoivent des changements limités.

## Vérifications effectuées

- `php backend/bin/lint.php` : tous les fichiers PHP du backend ont passé la vérification syntaxique.
- `php backend/tests/run.php` : 17 tests réussis.
- `php backend/tests/client_features.php` : isolation des tenants, annonce expirée, playlist filtrée, contact et demandes de prière vérifiés sur SQLite en mémoire.
- `php backend/tests/youtube.php` : 31 tests réussis.
- `flutter test test/client_features_test.dart test/youtube_test.dart test/bible_local_test.dart` : 23 tests réussis avant le dernier test de résilience. `flutter test test/client_features_test.dart` : 7 tests réussis, dont l'accès aux services lorsque YouTube est indisponible. Les scénarios couvrent carrousel, prière, dons sans prestataire, contact vide, affichage à 320 px, navigation et Bible locale.
- `dart analyze` sur les nouveaux fichiers Flutter, l'accueil et leur test : aucune anomalie.

## Non exécuté, configuration et déploiement

Aucune migration n'a été appliquée à la base de production. Aucun appel API réel, upload sur Hostinger, build natif Android/Windows, transaction financière ni test de webhook n'a été exécuté. La migration MySQL doit être essayée sur une copie de la base avant publication. Les coordonnées de chaque église, les méthodes de versement et les annonces doivent être vérifiées et saisis par un administrateur ; le paiement demande un prestataire et ses spécifications validés. Les traductions complètes des nouveaux écrans au-delà des titres principaux restent à compléter.

Ordre de déploiement proposé :

1. Sauvegarder la base existante avec `php bin/backup-database.php` et conserver la copie hors du serveur.
2. Vérifier `php bin/migration-status.php`, déployer le backend puis appliquer `php bin/migrate.php` sur la base de recette ; vérifier la migration 013 et les six nouvelles réponses API.
3. Vérifier les rôles et CSRF dans `/admin/client/announcements`, `/playlists`, `/contact`, `/prayers` et `/methods`. Saisir un jeu de données réel de recette ; confirmer qu'une autre église ne le voit pas.
4. Publier la nouvelle application Flutter après contrôle manuel Android/Windows. Vérifier le carrousel, les liens, le lecteur, le formulaire de prière, la copie et l'absence de paiement intégré.
5. Planifier quotidiennement `php bin/purge-prayer-requests.php` et fixer la durée de conservation retenue par l'église. Surveiller les erreurs sans journaliser les messages privés.
6. Répéter sur la production après validation de la recette. Garder le rollback uniquement comme procédure de restauration contrôlée, puisqu'il efface des données.
