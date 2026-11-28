# Validation finale Hostinger CHBP — 3 août 2026

## Résumé

Le paquet final est validé localement, mais **n’a pas été déployé automatiquement** : aucun accès Hostinger/cPanel n’a été fourni et la sauvegarde distante obligatoire ne peut pas être garantie depuis le poste local. La production accessible reste sur l’ancienne version : les API programmes et rediffusions retournent HTTP 500, les nouveaux endpoints retournent 404 et les pages publiques redirigent vers le login.

État migrations Hostinger : **NOT TESTED** depuis le terminal distant. État schéma local : **PASS** pour les neuf migrations et les colonnes API. Décision mobile : **NON PRÊT POUR TEST MOBILE**.

## Tableau de validation

| Élément | État | Justification |
|---|---|---|
| Archive auditée | PASS | Structure contrôlée, `.env` absent, ressources et scripts présents. |
| Sauvegarde SQL locale | PASS | Script validé sur `chbp_test`, 32 392 octets. |
| Sauvegarde SQL Hostinger | NOT TESTED | Doit être exécutée avant téléversement. |
| Sauvegarde `.env`/uploads/storage | NOT TESTED | Action manuelle Hostinger obligatoire. |
| Préflight environnement | PASS local | Variables, extensions, HTTPS, timezone, token et MySQL contrôlés sans afficher de valeur. |
| Cohérence migrations | PASS local | 001–009 : historique et schéma complets. |
| Cohérence migrations Hostinger | NOT TESTED | Exécuter `migration-preflight.php`. |
| API chaînes production | PASS | HTTP 200. |
| API programmes production | FAIL | HTTP 500. |
| API rediffusions production | FAIL | HTTP 500. |
| Nouveaux endpoints production | FAIL | HTTP 404 : paquet non déployé. |
| Page publique production | FAIL | Redirection 302 vers `/admin/login`. |
| Responsive local | PASS | 320, 375, 390, 768, 1024, 1366, 1920 px sans débordement sur accueil/login. |
| Sécurité fichiers sensibles | PASS production | `.env` et sauvegardes privées renvoient 403. |
| Direct HLS | NOT TESTED | Aucun flux actif. |

## Sauvegarde obligatoire avant déploiement

Dans le terminal Hostinger, depuis la racine backend :

```bash
php bin/deployment-preflight.php
php bin/backup-database.php
```

La seconde commande doit afficher `BACKUP_OK`, le chemin, la date et une taille non nulle. Télécharger ensuite cette sauvegarde hors du serveur. Depuis le gestionnaire de fichiers Hostinger, créer également une archive privée contenant `.env`, `public/uploads/`, `storage/` et les configurations locales. Ne pas continuer si une sauvegarde échoue.

Nom conseillé de la sauvegarde de fichiers : `chbp-files-before-20260803-HHMM.zip`. Conserver la sauvegarde SQL sous `storage/private/backups/` et en télécharger une copie.

## Comparaison production / paquet

La comparaison HTTP prouve que la production ne contient pas encore les fichiers suivants : `public.css`, `public-player.js`, pages publiques et routes mobiles spécialisées. Le paquet ajoute aussi `RateLimiter.php`, `schema-audit.php`, `migration-preflight.php`, `deployment-preflight.php` et `backup-database.php`.

Ne jamais écraser : `.env`, `public/uploads/`, `storage/`, logs, sauvegardes, credentials ou configurations locales.

## Ordre sécurisé des commandes Hostinger

Après sauvegarde et téléversement des seuls fichiers applicatifs :

```bash
php bin/deployment-preflight.php
php bin/migration-status.php
php bin/migration-preflight.php
```

Si `migration-preflight.php` affiche `MIGRATION_PREFLIGHT_BLOCKED`, arrêter : ne pas lancer les migrations. Copier toute la sortie non sensible pour analyse.

Si le résultat est `MIGRATION_PREFLIGHT_OK` :

```bash
php bin/migrate.php
php bin/schema-audit.php
```

Résultat attendu : `Schéma compatible avec les API auditées.`

## Retour arrière

En cas d’erreur après téléversement :

1. remettre les anciens fichiers applicatifs depuis l’archive Hostinger créée avant déploiement ;
2. conserver le `.env`, uploads et logs actuels ;
3. restaurer la base uniquement si une migration a modifié le schéma ou les données ;
4. importer la sauvegarde SQL depuis phpMyAdmin ou le terminal ;
5. revalider `/api/v1/health` avant de rouvrir l’administration.

Les migrations 001–009 ne fournissent pas de rollback automatique. La sauvegarde SQL constitue donc le rollback fiable.

## Résultats HTTP production avant déploiement

| URL | HTTP | Résultat |
|---|---:|---|
| `/` | 302 | Redirection vers login, ancienne version. |
| `/api/v1/health` | 200 | API et MySQL connectés. |
| `/api/v1/channels` | 200 | Liste valide. |
| `/api/v1/channels/chbp-tv` | 200 | Détail valide, chaîne hors ligne. |
| `/api/v1/programs` | 500 | Blocage schéma/requête. |
| `/api/v1/replays` | 500 | Blocage schéma/requête. |
| `/api/v1/channels/chbp-tv/programs` | 404 | Nouvelle route non déployée. |
| `/api/v1/programs/current` | 404 | Nouvelle route non déployée. |
| `/channels/chbp-tv` | 302 | Page publique non déployée. |
| `/.env` | 403 | Protégé. |
| `/storage/private/backups/` | 403 | Protégé. |

Des délais et timeouts intermittents ont été observés sur Hostinger pendant la dernière matrice HTTP ; ils devront être surveillés après déploiement.

## Tests locaux exécutés

- PHP : 50+ fichiers syntaxiquement valides.
- Unitaires PHP : 13/13.
- Intégrations MySQL transactionnelles : 7/7, rollback réussi.
- Flutter ciblé : 16/16.
- Préflight déploiement : PASS.
- Préflight migrations 001–009 : PASS.
- Audit schéma : PASS.
- Sauvegarde SQL locale : PASS.
- Responsive : 7 largeurs, PASS sur les pages testées.
- JavaScript page hors ligne : aucune erreur observée.

Tests non exécutés : sauvegarde Hostinger, migrations Hostinger, CRUD distant, authentification valide distante, Firefox/Edge réels, calendrier complet, HLS actif et charge multi-appareils.

## Limitations

- Le direct dépend de MediaMTX, OBS/FFmpeg et Cloudflare Tunnel.
- `live.fermekilo6.com` sert actuellement le backend ; il faudra idéalement réserver `api.fermekilo6.com` à l’API et `live.fermekilo6.com` au flux.
- Hostinger mutualisé convient à l’API et au back-office, pas à la distribution vidéo massive.
- Les migrations historiques ne disposent pas de rollback automatique.
- Le calendrier complet et certains écrans avancés restent incomplets.

## Verdict

**NON PRÊT POUR TEST MOBILE**

Blocages précis : erreurs HTTP 500 sur programmes/rediffusions en production, nouvelles routes non déployées, migrations Hostinger non auditées/exécutées, CRUD distant non validé et sauvegarde distante non confirmée. Le direct peut rester `NOT TESTED` sans flux actif, mais les API programmes et rediffusions doivent d’abord passer en HTTP 200.
