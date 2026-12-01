# SmartDTM — comptes My DTM et tableau de bord

Date : 1 décembre 2026. Correctif local uniquement ; aucune modification directe sur Hostinger.

## Causes établies dans le code

- `/admin/users` gère la table `users`, celle des **administrateurs**. Sa route vérifie `users.manage`. Un compte administrateur sans ce droit reçoit normalement HTTP 403. Le rôle exact du compte utilisé sur Hostinger n'a pas été consulté ; cette cause d'autorisation distante reste donc à confirmer. Créer un pasteur dans cette table aurait mélangé les administrateurs et les membres My DTM.
- Le tableau de bord précédent présentait trois compteurs anciens et le dernier état d'une chaîne de diffusion, sans les annonces, pensées, playlists et membres My DTM. Il ouvrait aussi des données de chaînes dont la vue ne se servait plus.

## Changements codés

- `/admin/client/thought-auth` devient l'espace « Membres My DTM ». Un administrateur de l'église (`tenant_admin` ou `super_admin`) peut y créer un membre, pasteur ou responsable avec nom, e-mail et mot de passe temporaire d'au moins 12 caractères, puis attribuer explicitement le droit de publication. Le compte est créé dans `smartdtm_members`, sans jeton membre livré à l'administrateur et sans accès à `/admin`. Le membre peut se connecter à My DTM et modifier son profil et son mot de passe. Les comptes My DTM déjà inscrits peuvent aussi recevoir ou perdre ce droit depuis la même page.
- Les rôles `editor`, `viewer` et autres comptes dépourvus du droit privé ne peuvent toujours pas attribuer des droits de publication. Le message de 403 sur `/admin/users` explique désormais la différence entre les deux types de comptes. Le dashboard n'affiche l'action « Ajouter un membre My DTM » qu'aux administrateurs habilités.
- Le dashboard utilise des compteurs tenant-scoped des données SmartDTM actuelles : membres, auteurs habilités, annonces et pensées actives, vidéos validées **en base**, vidéos en préparation, playlists publiées et programmes à venir. Une métrique dont la table ou la colonne manque affiche « — » plutôt qu'un faux zéro. La lecture réelle d'un MP4 reste à vérifier séparément.
- La présentation du dashboard et de la page des membres reprend Montserrat, le bleu nuit et le doré SmartDTM, avec des grilles adaptées aux petits écrans.

## Fichiers de ce correctif

`backend/app/Services/MemberAuthService.php`, `backend/app/Controllers/ClientFeaturesController.php`, `backend/app/Repositories/AdminRepository.php`, `backend/app/Views/admin/dashboard.php`, `backend/app/Views/admin/client/thought_auth.php`, `backend/app/Views/errors/403.php`, `backend/app/Views/layouts/header.php`, `backend/public/index.php`, `backend/public/assets/smartdtm-admin-overview.css`, `backend/bootstrap/app.php`, `backend/tests/member_auth.php`, `backend/tests/smartdtm_dashboard.php`.

## Tests locaux

- `php backend/tests/member_auth.php` : réussi, notamment création par administrateur sans jeton, authentification ultérieure, isolation par église et absence de droit automatique pour un membre ordinaire.
- `php backend/tests/smartdtm_dashboard.php` : réussi, métriques du bon locataire et nom réel de l'église.
- `php -l` : réussi pour les contrôleurs, repository et vues concernés.
- Aucun HTTP Hostinger ni capture de navigateur réelle n'a été vérifié. Le rôle du compte qui a reçu le 403 et l'état de la migration 021 sur Hostinger restent inconnus.

## Déploiement et recette

1. Vérifier que la migration `021_smartdtm_thoughts_profile.sql` du jalon précédent a été appliquée **uniquement sur la base SmartDTM** après 019 et 020. Ne pas modifier Losambo Connect.
2. Déployer les fichiers PHP et CSS de ce correctif ensemble. Le changement de version des assets dans `backend/bootstrap/app.php` force le chargement du nouveau style.
3. Avec un compte `tenant_admin` ou `super_admin`, ouvrir `/admin/client/thought-auth`, créer un compte My DTM de test, puis vérifier sa ligne en base, sa connexion dans l'application, sa photo et la modification de son profil. Vérifier qu'un compte ordinaire ne publie pas et qu'un pasteur autorisé publie.
4. Ouvrir `/admin` et comparer chaque compteur aux requêtes de lecture sur la même base et le même `tenant_id`. Vérifier l'affichage mobile et desktop. `/admin/users` reste réservé aux comptes administrateurs.
5. Si le compte actuel reçoit aussi 403 sur `/admin/client/thought-auth`, vérifier son rôle dans la table `users` du locataire SmartDTM avec un administrateur habilité. Ne pas élever ses droits sans décision explicite de l'église.
