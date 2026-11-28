# Déploiement rapide sur Hostinger

1. Ouvrir le dossier racine associé à `live.fermekilo6.com`.
2. Supprimer ou renommer le fichier Hostinger `index.html`.
3. Téléverser le **contenu** de l'archive, pas son dossier parent.
4. Vérifier que `.htaccess`, `index.php`, `public/`, `app/`, `bootstrap/`, `config/` et `database/` sont au même niveau.
5. Copier `.env.example` vers `.env` sur le serveur et saisir les vrais paramètres MySQL Hostinger. L'application charge uniquement le fichier nommé exactement `.env` ; modifier `.env.example` ou un fichier « environment adapter » ne configure pas l'exécution.
6. Choisir PHP 8.1+ et activer PDO MySQL, mbstring, fileinfo et OpenSSL.
7. Appliquer les migrations : `php bin/migrate.php`, puis `php bin/seed.php`.
8. Tester `/api/v1/health`, `/admin/login`, puis `/api/v1/channels`.

La meilleure configuration reste un DocumentRoot pointant directement vers `public/`. Le point d'entrée racine fourni fonctionne quand ce réglage n'est pas disponible.

Les secrets ne doivent jamais être écrits dans `config/config.php`. Le chargeur prend en charge les hébergements mutualisés qui désactivent `putenv()` en utilisant directement `$_ENV` et `$_SERVER`.

Si `/public/index.php` renvoie 500, consulter les journaux PHP : les causes habituelles sont un `.env` absent, des identifiants MySQL incorrects ou des migrations non appliquées.
