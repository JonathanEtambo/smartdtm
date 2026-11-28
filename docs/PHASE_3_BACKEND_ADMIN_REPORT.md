# Phase 3 — Backend et administration

## Audit initial

Le backend contenait une migration initiale de 19 tables, une configuration PDO, un repository de rediffusions et un front controller renvoyant surtout des tableaux vides. Il n’existait ni MVC complet, authentification, CSRF, permissions, administration, actualités, audit, uploads ni tests backend.

## Livraison

- architecture autoloadée `Controllers/Repositories/Services/Middleware/Validation/Security/Support/Views` compatible PHP 8.1 et cPanel ;
- configuration exclusivement par environnement ;
- connexion administrateur, session durcie, verrouillage, journalisation et création CLI du premier compte ;
- matrice des cinq rôles et permissions serveur ;
- isolation multi-tenant dans les repositories ;
- migrations 002–008 sans modification de 001 ;
- programmes avec conflits et calcul courant/suivant ;
- rediffusions, actualités, catégories et traductions ;
- branding et flux configurables ;
- API `/config`, `/home`, `/channels`, `/programs`, `/replays`, `/categories`, `/news`, `/search`, `/channels/{id}/live` ;
- portail responsive CHBP Premium et documentation cPanel/sécurité/exploitation ;
- validation d’upload, test HLS borné et runner de tests sans PHPUnit.

## Validation et limites

PHP/MySQL ne sont pas installés sur le poste de développement : aucune exécution PHP, migration réelle ou test HTTP ne peut honnêtement être déclaré ici. Les validations statiques et l’inventaire sont consignés. Après déploiement, exécuter `php -v`, `php -m`, la syntaxe récursive, `php backend/tests/run.php`, importer les migrations dans une base vierge puis tester les routes avec cURL.

Les vues CRUD détaillées de chaque module, l’installateur Web temporaire et les statistiques avancées restent à compléter en Phase 4. Le socle d’autorisation, le schéma et les services métier sont prêts pour ces écrans.
