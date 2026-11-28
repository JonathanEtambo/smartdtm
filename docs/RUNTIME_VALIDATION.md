# Validation PHP/MySQL

État local : `LOCAL_RUNTIME_NOT_AVAILABLE`. PHP et MySQL n’ont pas été trouvés ; aucune sortie d’exécution n’est inventée.

Sur cPanel ou une machine PHP 8.1+ :

```bash
php -v
php -m
cd backend
php bin/diagnose.php
php bin/lint.php
php bin/migration-status.php
php bin/migrate.php
php bin/seed.php
php bin/create-admin.php
php tests/run.php
php bin/http-smoke-test.php https://api.domaine.com
```

Créer d’abord une base de test vide. Vérifier tables, clés étrangères, index, `utf8mb4`, texte cyrillique, isolation tenant et absence d’erreurs SQL dans les réponses. Tester ensuite le portail dans un navigateur desktop et mobile.
