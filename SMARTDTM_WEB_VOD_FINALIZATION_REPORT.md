# SmartDTM — finalisation Web et VOD

Date : 26 novembre 2026. **Jalon non terminé : aucune publication et lecture d'un MP4 original n'a été validée sur l'installation distante.** Aucun changement de production ou de Losambo Connect n'a été effectué.

## État et causes

L'API, l'administration, le formulaire vidéo, le worker CLI, les playlists VOD, les annonces Flutter et les lecteurs existaient déjà. Le précédent jalon a rendu `channel_id` facultatif et généré le slug côté serveur. Le test PHP local confirme que le worker rejette les sources dangereuses ; il ne prouve pas son exécution sur Hostinger.

La racine `/` appelait directement `ChannelStreamingService::publicList()`. Cette dépendance permettait à une erreur SQL des chaînes de faire échouer l'accueil. C'est une cause **démontrée par le code local**, pas une preuve que l'exception distante de `/` et celle de `/api/v1/channels` ont exactement la même origine. Les journaux PHP et le schéma actif restent nécessaires. L'API VOD publique renvoyait `data=[]` au dernier contrôle : la cause exacte côté base/worker n'est pas connue.

## Modifications locales

- `/` utilise maintenant une page mono-église indépendante de la requête des chaînes. Elle lit séparément le nom de l'église, le contact, les annonces, les playlists VOD et les dernières rediffusions publiées. Une erreur sur une section est journalisée avec `request_id` sans supprimer toute la page. Aucun contenu d'un autre tenant n'est affiché si `SMARTDTM_CHURCH_TENANT_ID` n'est pas défini.
- La nouvelle page publique reprend le logo SmartDTM et la police Montserrat du dépôt, avec une navigation et des cartes adaptatives. Elle affiche les contenus réellement retournés par les repositories et masque les sections VOD/annonces vides. Elle ne crée aucun faux direct. Le menu Direct sera ajouté après validation d'une source YouTube active et de son lien officiel.
- La barre latérale de l'administration est regroupée autour des contenus, diffusions, communauté et administration. Elle continue à masquer chaque lien selon les permissions existantes ; les contrôles serveur restent actifs. Les menus secondaires restent accessibles par les routes existantes, sans suppression de données ni changement de rôles.
- Le formulaire vidéo simplifié du jalon précédent et le verrou de tenant fixe demeurent. Les comptes administrateurs restent dans le système actuel ; plusieurs comptes peuvent appartenir à la même église. `SMARTDTM_CHURCH_TENANT_ID=0` signale l'absence de configuration publique. Sa valeur réelle doit être déterminée avant mise en service.

## Publication et hébergement

Le worker `video-process.php` récupère une vidéo `pending`, vérifie les droits et la source, utilise FFprobe puis copie un MP4 H.264/AAC compatible ou transcode avec FFmpeg, calcule taille/SHA-256 et met le statut à `ready` avec la publication demandée. En échec il enregistre `failed`. Les capacités PHP CLI, Cron, `proc_open`, FFmpeg, FFprobe, permissions, espace disque et limites d'upload **du serveur** n'ont pas été vérifiées. Les migrations 015 et 016 sont préparées dans le dépôt ; leur application complète sur la base SmartDTM n'est pas prouvée. Aucune migration n'a été exécutée.

Le diagnostic serveur autorisé doit recueillir `php backend/bin/vod-diagnose.php <tenant réel>`, `php backend/bin/diagnose-channels.php <tenant réel>`, les journaux PHP corrélés et la sortie de `php -v`, `ffprobe -version`, `ffmpeg -version`, `php -r "var_export(function_exists('proc_open'));"`, ainsi que les limites PHP et l'état du Cron. Si l'hébergement ne permet pas le traitement, utiliser un worker sur une machine SmartDTM séparée ayant accès sûr au stockage privé et à la base isolée, ou préparer les MP4 hors serveur avec FFprobe et une procédure de transfert vérifiable. Ne pas retirer la validation du média.

## Fichiers de ce jalon

`backend/public/index.php`, `backend/app/Views/public/home.php`, `backend/public/assets/smartdtm-home.css`, `backend/public/assets/Montserrat-Variable.ttf`, `backend/app/Views/layouts/header.php`, `backend/public/assets/admin.css`, `backend/tests/public_home.php` et ce rapport. Les modifications antérieures du formulaire, du contrôleur, du worker et des migrations ont été conservées.

## Vérifications

| Vérification | Résultat |
| --- | --- |
| `php backend/tests/public_home.php` | PASS : identité unique, annonce issue des données et état sans configuration. |
| `php backend/tests/api_500_routes.php` | PASS : routes API locales, catalogues vides et isolation. |
| `php -l` de la nouvelle vue et du routeur | Aucune erreur de syntaxe. |
| `git diff --check` ciblé | Aucune erreur. |

Non exécutés : upload réel, publication et lecture MP4, tests sur MySQL/Hostinger, Cron, FFmpeg/FFprobe distants, recette visuelle responsive Web, plusieurs sessions administratives, vidéo dans Flutter. Aucun élément de ce jalon n'a été déployé ou vérifié sur le serveur. L'erreur distante `/api/v1/channels?language=fr` reste non résolue faute de journal et schéma. Le téléchargement privé n'a pas été modifié.

## Déploiement, recette et retour arrière

1. Confirmer la séparation de SmartDTM et Losambo Connect, sauvegarder l'installation SmartDTM, identifier le vrai `tenant_id` et configurer `SMARTDTM_CHURCH_TENANT_ID`. Vérifier les migrations 015/016 et le Cron sans appliquer de changement à une base partagée.
2. Déployer les seuls fichiers Web/PHP de ce jalon sur une instance de test SmartDTM. Vérifier `/`, `/api/v1/health`, `/api/v1/channels`, `/api/v1/replays`, annonces et playlists en relevant les `X-Request-ID` et journaux. Une section vide ne doit pas produire HTTP 500.
3. Effectuer une recette avec un petit MP4 original autorisé : upload, `pending` → `running` → `ready`, publication, URL HTTP 200/206, API, site, Flutter Android et Windows. Vérifier aussi les cas d'erreur et les permissions de plusieurs administrateurs.
4. En cas de régression, restaurer les fichiers Web/PHP précédents depuis la sauvegarde. Aucune migration nouvelle n'étant appliquée par ce jalon, le retour arrière n'exige pas de suppression de données.

**Implémenté localement :** nouvelle racine et menu administratif. **Testé localement :** tests PHP ci-dessus. **Déployé :** non. **Validé sur serveur :** non. **Validé dans Flutter avec une vraie vidéo :** non.
