# Manifeste FTP Hostinger — CHBP

Source locale : `C:\Users\jodzo\StudioProjects\chbpconnect\backend`

Destination : la racine FTP qui contient déjà le `index.php` actuellement utilisé par `live.fermekilo6.com`.

## Ne jamais envoyer ou remplacer

- `.env`
- `public/uploads/`
- `storage/`
- logs et sauvegardes
- credentials ou configurations locales

## Fichiers racine à remplacer

- `.htaccess`
- `index.php`
- `.env.example` peut être envoyé, mais ne doit jamais remplacer `.env`

## Fichiers applicatifs à remplacer

- `app/Middleware/Permission.php`
- `app/Repositories/AdminRepository.php`
- `app/Services/AuthService.php`
- `app/Services/ChannelStreamingService.php`
- `app/Services/StreamCheckService.php`
- `app/Support/RateLimiter.php`
- `app/Views/admin/dashboard.php`
- `app/Views/layouts/header.php`
- `app/Views/errors/403.php`
- `app/Views/public/channels/index.php`
- `app/Views/public/channels/show.php`
- `bootstrap/app.php`
- `config/config.php`

## Fichiers publics à remplacer ou ajouter

- `public/.htaccess`
- `public/index.php`
- `public/assets/admin.css`
- `public/assets/admin.js`
- `public/assets/public.css`
- `public/assets/public-player.js`

## Outils CLI à ajouter

- `bin/backup-database.php`
- `bin/deployment-preflight.php`
- `bin/migration-preflight.php`
- `bin/schema-audit.php`
- `bin/expire-heartbeats.php`
- les outils de migration existants sous `bin/`

## Base de données

Envoyer `database/migrations/` sans exécuter immédiatement `migrate.php`. Après envoi, lancer d’abord :

```bash
php bin/deployment-preflight.php
php bin/backup-database.php
php bin/migration-status.php
php bin/migration-preflight.php
```

## Contrôle FTP immédiat

Après transfert, vérifier dans le client FTP que ces fichiers existent à la destination :

```text
public/assets/public.css
public/assets/public-player.js
app/Views/public/channels/index.php
bin/deployment-preflight.php
```

Puis purger le cache Hostinger et tester `https://live.fermekilo6.com/assets/public.css`. Cette URL doit retourner HTTP 200 et ne doit pas rediriger vers le login.
