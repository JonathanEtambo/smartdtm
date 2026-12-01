# Connexion My DTM sur le Web

## Cause constatée

`/admin/login` authentifie les comptes de la table administrative `users`. Les comptes pasteur et membre sont dans `smartdtm_members` et s'authentifient par `/api/v1/member/login`. Les utiliser sur la page administrateur échoue donc normalement. Un compte My DTM ne reçoit pas les permissions d'administration.

## Correction dans le dépôt

- Nouvelle page `/my-dtm` pour l'inscription et la connexion des membres, accessible depuis l'accueil public et la page de connexion administrateur.
- La page utilise les routes My DTM existantes pour le profil, la photo et le mot de passe. Un pasteur ou responsable autorisé peut créer et modifier ses pensées. Les droits restent vérifiés par l'API.
- Session Web via le cookie membre `smartdtm_member_media`, limité à `/api/v1/`, `HttpOnly`, `SameSite=Lax` et `Secure` sous HTTPS. Aucun jeton n'est stocké dans le navigateur par JavaScript. Les écritures par cookie exigent l'origine du site et `X-Requested-With: XMLHttpRequest`.
- Les requêtes Flutter avec jeton Bearer conservent leur fonctionnement. La connexion administrateur reste réservée aux comptes administratifs.

## Fichiers concernés par ce correctif

`backend/app/Controllers/MemberMediaController.php`, `backend/app/Controllers/ThoughtsController.php`, `backend/app/Views/auth/login.php`, `backend/app/Views/public/home.php`, `backend/app/Views/public/my_dtm.php`, `backend/public/index.php`, `backend/bootstrap/app.php`, `backend/public/assets/smartdtm-my-dtm.css`, `backend/public/assets/smartdtm-my-dtm.js`.

Le travail préalable sur les comptes, pensées et profils inclut `backend/database/migrations/021_smartdtm_thoughts_profile.sql` et d'autres fichiers déjà modifiés dans le dépôt. Cette migration doit être appliquée sur la base SmartDTM avant d'utiliser les nouveaux champs. Ne pas l'appliquer à Losambo Connect.

## Vérifications locales

- Syntaxe PHP des contrôleurs, vues et routeur modifiés : OK.
- `node --check backend/public/assets/smartdtm-my-dtm.js` : OK.
- Rendu PHP de la vue Web : formulaires de connexion, inscription, profil et pensées présents ; ressources CSS/JS référencées : OK.
- Tests PHP `member_auth`, `thoughts`, `home_thoughts`, `smartdtm_dashboard`, `client_features`, `admin_announcement_post` : OK.
- `git diff --check` : aucune erreur de diff ; avertissements locaux de conversion LF/CRLF uniquement.

Aucune connexion Web réelle sur Hostinger ni connexion Flutter réelle avec un compte pasteur n'a été vérifiée ici.

## Déploiement et recette

1. Déployer les fichiers backend concernés ainsi que les changements préalables sur les comptes et pensées. Vérifier que la migration 021 est appliquée **uniquement** à la base SmartDTM et que `SMARTDTM_CHURCH_TENANT_ID` pointe vers l'église attendue.
2. Ouvrir `https://live.fermekilo6.com/my-dtm`. Se connecter avec le compte pasteur ou membre créé dans My DTM. `/admin/login` reste pour les administrateurs.
3. Vérifier le profil, la déconnexion puis la reconnexion. Avec un pasteur autorisé, créer une pensée brouillon puis la publier ; vérifier son affichage public. Avec un membre ordinaire, vérifier que la publication est absente et que l'API la refuse.
4. Se connecter avec le même compte dans l'application Android ou Windows après mise à jour du backend. Vérifier l'affichage du profil et des pensées.

En cas d'échec sur Hostinger, relever l'URL, le code HTTP et le code JSON de la réponse réseau, sans transmettre de cookie, mot de passe ou jeton.
