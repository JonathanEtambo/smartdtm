# SmartDTM — pensées spirituelles, accueil et profils My DTM

Date : 1 décembre 2026. État : **implémenté localement, non déployé et non validé sur Hostinger ni sur appareils réels**.

## Ce qui est codé

- Les annonces ordinaires conservent leur module. La migration 021 leur ajoute un `content_type` dont la valeur par défaut est `announcement`. Le catalogue existant filtre ce type afin qu'une pensée ne devienne pas une annonce.
- Les pensées du jour et de la semaine réutilisent `announcements`. Le texte, le titre facultatif, la référence biblique, l'image facultative, l'auteur My DTM, le consentement, le statut et la fenêtre UTC sont enregistrés. La fin est calculée à minuit à Kinshasa, au prochain jour ou au lundi suivant. Une pensée expirée reste en base mais quitte automatiquement la route publique.
- `GET /api/v1/thoughts` retourne uniquement les pensées publiées, actives, avec consentement et du locataire SmartDTM configuré. `GET /api/v1/member/thoughts` liste les propres pensées du membre. `POST /api/v1/member/thoughts` crée ; `POST /api/v1/member/thoughts/{id}` modifie uniquement les siennes. L'identité de l'auteur est déduite du jeton, jamais du corps JSON.
- La publication requiert à la fois `thoughts_role` (`pastor` ou `leader`) et `thoughts_publish_enabled=1`. Toute inscription crée un membre ordinaire. Seul un administrateur du locataire peut attribuer ces droits dans `/admin/client/thought-auth`. Cette page permet aussi de modifier le texte et le statut de toutes les pensées du locataire et de consulter l'historique. Les comptes administrateurs et My DTM restent distincts.
- `POST /api/v1/member/thoughts/image` et `POST /api/v1/member/profile/photo` utilisent le service d'upload existant. Contrôles côté serveur : jeton, MIME réel JPG/PNG/WebP, extension, taille maximale de 5 Mo, dimensions de 32 à 5000 pixels, nom aléatoire, dossier du locataire et présence physique après déplacement. `DELETE /api/v1/member/profile/photo` restaure l'avatar par défaut. Les anciens fichiers photo sont nettoyés après remplacement ou retrait. Les dossiers d'images interdisent l'indexation et l'exécution CGI.
- L'écran My DTM affiche la photo, le nom, l'e-mail, le droit de publication réel, la modification du profil, le changement et le retrait de la photo, le mot de passe et la déconnexion. L'inscription garde ses quatre champs essentiels et accepte une photo facultative, envoyée après création du compte. Elle dispose d'un affichage du mot de passe et d'un indicateur de chargement. La session sécurisée existante n'a pas été remplacée.
- L'écran Flutter « Mes pensées » propose l'image facultative, le fond SmartDTM, une carte de prévisualisation, le consentement explicite, les statuts et la liste de ses pensées. L'accueil Flutter affiche les pensées actives dans des cartes qui grandissent avec le texte. Le site public `home.php` affiche les deux formulations demandées dans l'ordre et une section « Pensées du jour et de la semaine » uniquement avec les données publiées réelles.
- Les cartes utilisent le bleu nuit, le doré, Montserrat, un dégradé de lisibilité et des transitions discrètes. Le Web ajoute une profondeur légère au survol et respecte `prefers-reduced-motion`. Flutter ajoute une inclinaison discrète au survol ou au toucher et consulte la préférence de réduction d'animation. Les cartes n'ont pas de hauteur fixe qui tronque un long texte.

## Migration préparée

`backend/database/migrations/021_smartdtm_thoughts_profile.sql` est **additive**. Elle nécessite les tables `announcements` (013) et `smartdtm_members` (019) et la colonne `display_name` (020). Aucune migration n'a été exécutée sur Hostinger. Avant application, vérifier dans phpMyAdmin que la base sélectionnée est bien celle de SmartDTM et que les colonnes n'existent pas déjà :

```sql
SELECT DATABASE();
SHOW COLUMNS FROM announcements LIKE 'content_type';
SHOW COLUMNS FROM smartdtm_members LIKE 'display_name';
SHOW COLUMNS FROM smartdtm_members LIKE 'photo_url';
SHOW TABLES LIKE 'smartdtm_member_tokens';
```

Faire une sauvegarde de la base SmartDTM, appliquer 021 **uniquement** sur celle-ci, puis déployer ensemble les fichiers PHP, les vues et les assets. Ne toucher ni à Losambo Connect ni à ses comptes. Si les tables ou colonnes 019/020 manquent, appliquer leurs migrations sur la base SmartDTM en suivant leur ordre, après vérification de l'état réel. Le code déployé dépend de 021 pour `/member/me`, les annonces et les pensées : appliquer la migration avant de le mettre en service.

## Fichiers modifiés ou ajoutés

Backend : `backend/database/migrations/021_smartdtm_thoughts_profile.sql`, `backend/app/Services/ThoughtsService.php`, `backend/app/Services/UploadService.php` (acceptation de l'extension `.jpeg` pour une vraie image JPEG), `backend/app/Controllers/ThoughtsController.php`, `backend/app/Controllers/MemberMediaController.php`, `backend/app/Controllers/ClientFeaturesController.php`, `backend/app/Repositories/ClientFeaturesRepository.php`, `backend/public/index.php`, `backend/app/Views/admin/client/thought_auth.php`, `backend/app/Views/layouts/header.php`, `backend/app/Views/public/home.php`, `backend/public/assets/smartdtm-landing.css`, `backend/bootstrap/app.php`, `backend/public/uploads/{thoughts,members}/.htaccess`.

Flutter : `lib/features/replays/data/{member_account,thoughts_repository}.dart`, `lib/features/replays/presentation/{member_video_player,my_dtm_screen,thoughts_screen}.dart`, `lib/features/youtube/presentation/youtube_catalog_screen.dart`, `pubspec.yaml`, `pubspec.lock` et les fichiers de référencement des plugins générés. `file_selector` 1.0.3 est ajouté pour sélectionner une image sur Android et Windows. [La documentation officielle du package](https://pub.dev/packages/file_selector) indique la prise en charge des deux plateformes.

Tests : `backend/tests/thoughts.php`, `backend/tests/home_thoughts.php` et les fixtures mises à jour `backend/tests/client_features.php`, `backend/tests/admin_announcement_post.php`.

## Vérifications locales exécutées

| Contrôle | Résultat |
| --- | --- |
| `php backend/tests/thoughts.php` | Réussi : refus du membre ordinaire, droit du pasteur, isolation par église, propriété de l'auteur, désactivation et limites jour/semaine de Kinshasa. |
| `php backend/tests/home_thoughts.php` | Réussi : Hero exact et rendu d'une pensée de test. Le texte de test n'est pas publié. |
| `php backend/tests/client_features.php` | Réussi : annonces et fonctions clientes existantes. |
| `php backend/tests/admin_announcement_post.php` | Réussi : publication ordinaire par la route admin. |
| `php backend/tests/member_auth.php` | Réussi : inscription, profil, mot de passe, isolation et révocation. |
| `php -l` sur les nouveaux services, contrôleurs, routes et vues | Réussi. |
| `dart analyze` sur les fichiers Flutter concernés | Réussi : aucune erreur lors de la dernière analyse achevée. |
| `dart pub get --offline` | Dépendances résolues et verrou mises à jour ; le processus a quitté avec le code 1 car la télémétrie Dart n'a pas pu écrire dans le profil Windows restreint. |
| `flutter test` ciblé | Impossible ici : le lanceur Flutter n'a produit aucune sortie avant interruption. Aucun résultat de test Flutter n'est revendiqué. |
| Android / Windows / Web sur serveur réel | Pas exécuté. Aucun appareil ni environnement Hostinger n'a été modifié. |

## Recette après déploiement

1. Vérifier `GET /api/v1/announcements` : seules les annonces classiques apparaissent. Vérifier `GET /api/v1/thoughts` : tableau vide tant qu'aucune pensée n'est publiée. Le HTTP réel n'a pas été vérifié ici.
2. Créer un compte My DTM de test, vérifier `GET /api/v1/member/me` : `can_publish_thoughts=false`, photo absente et session persistante après redémarrage. Tester l'upload puis le retrait d'une photo ; vérifier son existence sur le disque et l'URL générée.
3. Tester la publication sans droit : HTTP 403. Depuis `/admin/client/thought-auth`, autoriser explicitement un compte de test pasteur ou responsable. Tester qu'il peut publier, mais ne peut pas modifier la pensée d'un autre auteur ou d'une autre église.
4. Publier une pensée quotidienne avec image puis une hebdomadaire sans image. Vérifier la ligne MySQL, le fichier d'image, le consentement, les dates UTC, l'affichage Web et Flutter, la disparition après expiration et le fond SmartDTM par défaut.
5. Vérifier la création de compte, le profil et la photo sur Android et Windows, ainsi que la lisibilité sur petit écran et avec animations réduites. Vérifier séparément les annonces, vidéos, playlists, téléchargements, directs, Bible et notes.

## Limites restantes

- La migration 021 et les routes n'ont pas été appliquées ni interrogées sur Hostinger. Aucun compte de test réel, aucune photo et aucune pensée n'ont été créés sur le serveur. La publication de bout en bout reste à valider.
- Les tests d'upload PHP exigent un vrai POST HTTP et une base SmartDTM de test ; ils ne sont pas couverts par le test SQLite. Les tests Flutter sur Android et Windows restent à effectuer.
- Le recadrage de photo n'est pas implémenté. Une prévisualisation circulaire précède le changement de photo dans My DTM ; la sélection facultative à l'inscription ne recadre pas.
