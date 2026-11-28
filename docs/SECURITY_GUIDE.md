# Sécurité backend

PDO utilise les requêtes préparées natives et les exceptions. Les sorties HTML passent par `htmlspecialchars`. Les sessions ont `HttpOnly`, `SameSite=Lax` et `Secure` en HTTPS ; l’identifiant est régénéré à la connexion. Les formulaires POST sont protégés par CSRF.

Après cinq échecs, un compte est verrouillé quinze minutes. Les mots de passe utilisent `password_hash`/`password_verify` et doivent contenir au moins huit caractères, majuscule, minuscule et chiffre. Les permissions sont contrôlées côté serveur et chaque requête métier porte le tenant authentifié.

Les uploads acceptent PNG/JPEG/WEBP après vérification MIME par `fileinfo`, taille maximale et nom aléatoire. Stocker les vidéos massives hors du mutualisé. `APP_DEBUG=false` en production ; ne jamais exposer `.env`, migrations, logs ou jetons Cloudflare.

Avant mise en ligne : HTTPS, sauvegarde, permissions minimales, CORS explicite, test 403 inter-tenant, rotation des secrets et revue des journaux.
