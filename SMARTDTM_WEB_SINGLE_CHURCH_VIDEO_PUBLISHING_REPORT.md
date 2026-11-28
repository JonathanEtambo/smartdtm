# SmartDTM — Web mono-église et publication vidéo

Date : 26 novembre 2026. **Jalon non terminé.** Aucun MP4 original n'a été publié et lu de bout en bout sur le serveur SmartDTM pendant ce travail. Aucune migration ni modification de production ou de Losambo Connect n'a été effectuée.

## Audit et cause démontrée

Le formulaire d'administration imposait `channel_id` et un slug technique. `ReplayController::store()` refusait systématiquement la vidéo si aucune chaîne n'était sélectionnée, alors que `replays.channel_id` est nullable dans le schéma initial. Une église qui n'a pas encore de chaîne ne pouvait donc même pas soumettre son MP4 au worker. Cette cause est démontrée par le code ; elle ne prouve pas que ce soit la **seule** cause de l'échec sur l'hébergement. L'API publique renvoyait toujours `data=[]` au contrôle précédent, et `/api/v1/channels?language=fr` retournait 500.

La chaîne existante reste : upload privé → ligne `pending`/`processing` → worker CLI → FFprobe → copie du MP4 H.264/AAC compatible ou conversion FFmpeg → taille et SHA-256 → `ready` et statut demandé → API VOD → Flutter. Le worker n'est pas exécuté dans la requête Web. Son code et son test local ont été examinés ; sa présence dans le Cron de l'hébergeur et sa dernière exécution ne sont pas connues. FFmpeg, FFprobe, `proc_open`, l'espace disque et les permissions **sur le serveur** n'ont pas pu être vérifiés. Une vidéo peut donc encore rester `pending` après un upload réussi.

Les migrations 015 et 016 sont présentes dans le dépôt, sans preuve qu'elles soient entièrement appliquées dans la base active. Le diagnostic en lecture seule `php backend/bin/vod-diagnose.php <identifiant-église>` vérifie les colonnes attendues, les fichiers et les motifs d'exclusion des vidéos. Il doit être lancé seulement sur l'installation SmartDTM identifiée, sans migration automatique. La base `u151793918_live` observée précédemment n'est pas prouvée isolée de Losambo Connect.

## Corrections implémentées localement

- La chaîne associée est facultative à l'envoi ; si elle est choisie, son appartenance à l'église administrée reste contrôlée. Le slug est généré côté serveur si absent. Les droits, la validation MIME/extension, le stockage privé et le contrôle des autres relations restent actifs.
- Le formulaire « Publier une vidéo » suit trois étapes lisibles : fichier, informations, publication. Il montre le nom, la taille et la progression HTTP de l'envoi. La progression ne signifie **pas** que le traitement FFmpeg est achevé. Après la redirection, la prévisualisation existante expose les vrais champs `encoding_status` et `status`, avec relance CSRF pour un traitement échoué.
- Le contexte mono-église est disponible via `SMARTDTM_CHURCH_TENANT_ID`. Quand une valeur réelle supérieure à zéro est configurée, les routes publiques ignorent un `tenant_id` arbitraire du client et les sessions administratives d'un autre locataire reçoivent 403. La valeur `0` conserve la compatibilité locale en attendant la vérification de l'identifiant réel. Les tables, clés étrangères et comptes administrateurs sont conservés.
- Aucun téléchargement YouTube, changement Flutter, suppression de compte, modification de paiement ou migration destructive n'a été réalisé.

## Web, administration et limites

L'administration existante reste protégée par session, permissions et CSRF. Plusieurs utilisateurs peuvent partager le même `tenant_id` avec leurs rôles existants ; aucune nouvelle église n'est créée pour ajouter un administrateur. La navigation administrative et le site vitrine actuel n'ont **pas** encore été refondus intégralement : `/` présente toujours les chaînes, et le menu contient encore des modules techniques. Le site public mono-église demandé, son tableau de bord compact et les actions de gestion vidéo supplémentaires restent à implémenter. Il serait trompeur de les marquer terminés.

Les annonces publiques et la VOD Flutter restent liées aux API existantes. Une vidéo prête et publiée continuera à respecter les filtres de droits, date, locataire et origine de `ContentRepository`; aucun résultat réel nouveau n'a été vérifié. Le lecteur `media_kit` n'a pas été testé avec un nouveau MP4 dans ce jalon.

## Fichiers modifiés pour ce jalon

`backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/form.php`, `backend/config/config.php`, `backend/public/index.php`, `backend/.env.example`, et ce rapport. Les autres nombreuses modifications Git préexistantes ont été conservées.

## Tests exécutés

| Contrôle | Résultat |
| --- | --- |
| `php -l` sur le contrôleur, le formulaire, le routeur et la configuration modifiés | Aucune erreur de syntaxe. |
| `php backend/tests/video_processing.php` | PASS : source dangereuse refusée, aucune publication. |
| `php backend/tests/api_500_routes.php` | PASS : routes santé, VOD et chaînes avec/sans langue, listes vides, isolation locale. |

**Non exécutés :** upload HTTP réel d'un MP4 original, connexion de plusieurs administrateurs, test Cron/FFmpeg/FFprobe sur Hostinger, migrations 015/016 sur MySQL distant, lecture du média dans Flutter, recette responsive du nouveau formulaire et parcours public complet. Aucun fichier de démonstration n'a été présenté comme publication réelle.

## Déploiement et recette nécessaire

1. Identifier le document root, la base et les identifiants propres à SmartDTM ; vérifier la sauvegarde et l'absence d'impact sur Losambo Connect. Lire l'identifiant réel de l'unique église dans `tenants` et définir `SMARTDTM_CHURCH_TENANT_ID` à cette valeur. Ne pas supposer `1`.
2. Vérifier en lecture seule toutes les colonnes des migrations 015/016 avec `vod-diagnose.php`, les limites PHP (`upload_max_filesize`, `post_max_size`, `max_execution_time`), le stockage, `proc_open`, FFprobe, FFmpeg et la planification du worker. Appliquer uniquement les migrations additives manquantes sur la base SmartDTM isolée, après sauvegarde et procédure autorisée.
3. Déployer les fichiers PHP modifiés. Faire contrôler le formulaire par un administrateur autorisé, publier un petit MP4 original avec droits confirmés, relever l'identifiant et suivre `pending` → `running` → `ready` puis `published`. Si l'étape reste bloquée, recueillir le journal du worker et le code d'erreur affiché en prévisualisation.
4. Vérifier URL média HTTP 200 et Range 206, `/api/v1/replays`, playlist, catalogue Web et Flutter, lecture Android/Windows, puis tester les cas d'échec (taille, format, droits, espace, FFmpeg, fichier absent, permissions). Tester plusieurs comptes administrateurs et la tentative d'un autre locataire.
5. Achever la navigation et la page d'accueil Web mono-église, le tableau de bord et la table de gestion des vidéos avant de qualifier la refonte Web de terminée.

**Statuts :** implémenté localement pour le blocage de chaîne et le formulaire ; tests PHP locaux réussis ; non déployé ; non vérifié sur le serveur ; non vérifié dans Flutter avec une vidéo réelle.
