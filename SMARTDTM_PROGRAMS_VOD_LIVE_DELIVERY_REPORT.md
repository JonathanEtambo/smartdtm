# SmartDTM — jalon programmes, VOD et directs (26 novembre 2026)

## Statut

**Jalon incomplet.** Les changements décrits ci-dessous sont dans le dépôt local. Aucune migration n'a été exécutée, aucun fichier n'a été déployé et aucun parcours de publication n'a été validé sur le serveur, Windows ou Android pendant ce jalon.

## 1. Audit initial et causes prouvées

- Le formulaire administratif générique des programmes ne contient pas de titre ni de description et l'insertion ne crée pas `program_translations`. Il exige `channel_id` et `end_at`; la colonne `programs.channel_id` est `NOT NULL` dans le schéma initial. Cela empêche le scénario « programme d'église sans chaîne ».
- L'écran Flutter `ProgramsScreen` et les cartes de programmes de l'accueil utilisaient la liste fictive `mock_data.dart`.
- La page d'accueil Web lançait des lecteurs vidéo dans de petites cartes; il n'existait pas de page publique de lecture dédiée pour les fichiers hébergés.
- Le pipeline d'upload et le worker `backend/bin/video-process.php` existaient déjà. Le worker attend `encoding_status=pending`, vérifie les droits, sonde avec FFprobe, copie ou transcode en MP4, puis passe à `ready` et au statut demandé. Aucun état réel de la base ni exécution de ce worker sur l'hébergement n'a pu être observé ici.
- Le catalogue VOD existant filtre les fichiers par locataire, état `published`, encodage `ready`, droits et média vérifiés, dates et origine MP4/HLS autorisée. Un catalogue vide ne prouve donc pas que le formulaire est en panne.
- La synchronisation YouTube et son contrôle de fraîcheur existaient déjà. Aucune cause nouvelle de l'ancienneté du 13 novembre n'a pu être prouvée sans journaux et configuration serveur.

## 2. Module Programmes

- Migration additive `017_smartdtm_church_programs.sql` préparée : `channel_id` devient facultatif; ajout de `venue` et `youtube_video_id`. **À appliquer seulement à une base SmartDTM identifiée et sauvegardée.**
- Écran dédié « Publier un programme » : titre, description, type, lieu, début, fin facultative (deux heures par défaut), lien YouTube facultatif et statut métier. La catégorie est vérifiée dans le locataire de l'administrateur. Le lien YouTube doit être HTTPS et contenir un identifiant valide; sa saisie ne marque jamais un direct comme actif.
- Enregistrement transactionnel du programme et de sa traduction française; contrôle CSRF et permission `programs.manage` conservés. Le locataire provient de la session, jamais du formulaire. Le fuseau horaire provient de `tenants.timezone`, avec `Africa/Kinshasa` comme valeur de secours.
- L'affiche de programme, le changement de catégorie depuis cet écran et les filtres métier « cette semaine/passés » restent à finaliser. Le formulaire propose les catégories actives existantes.
- `/api/v1/programs` n'expose plus les brouillons et annulations. `?upcoming=1` limite aux futurs programmes publiés ou programmés. Les champs `starts_at` et `ends_at` portent le décalage horaire pour Flutter.
- L'accueil Web affiche les futurs programmes et `/programs/{id}` leur détail. Le détail public refuse les brouillons et les autres locataires.
- L'accueil et l'écran Programmes Flutter lisent l'API réelle; ils n'affichent plus les programmes fictifs de cet écran. Une erreur réseau produit un état d'erreur dans l'écran Programmes.

## 3. Vidéos et lecture Web

- Nouvelle route `/videos/{id}` et page de lecture responsive HTML5 : affiche, lecture native, progression, volume, plein écran, erreur de média, partage et bouton « Relire la vidéo » en fin de lecture. Aucun enchaînement automatique.
- L'accès à cette page utilise `ContentRepository::replay`, qui refuse les médias non publiés, non prêts ou non vérifiés. Les cartes de l'accueil ouvrent cette page.
- Le tableau de bord montre les vidéos prêtes publiées et celles en traitement; ses actions prioritaires sont « Publier un programme », « Publier une vidéo » et « Gérer les directs ».
- **Limite de sécurité restante :** le worker place les MP4 traités sous `public/uploads/replays`. Une URL connue peut donc être demandée directement, même si l'enregistrement est ensuite masqué. La prévisualisation sécurisée d'un brouillon nécessite une distribution média protégée et une vérification des règles du serveur; elle n'est pas déclarée réalisée.
- HLS Web : le lecteur HTML5 dépend des capacités natives du navigateur. Aucun support HLS JavaScript supplémentaire n'a été intégré ni validé.

## 4. Directs

- L'accueil Web lit les lignes de `youtube_videos` appartenant à l'église configurée. Il n'affiche « EN DIRECT confirmé » que pour une ligne `live` récente; une diffusion `upcoming` récente reçoit « Direct programmé ». Les directs intégrables utilisent l'IFrame officiel YouTube; les autres gardent un lien YouTube. Aucune archive YouTube n'entre dans le catalogue VOD.
- Un programme lié à l'identifiant d'un direct confirmé est présenté une seule fois dans l'accueil. Sa page détail propose le lecteur YouTube seulement quand l'état `live` récent est confirmé.
- Le module administratif YouTube existant conserve la gestion des chaînes, la vérification manuelle et les diagnostics de synchronisation; aucun job intensif ni changement de clé n'a été effectué.
- L'absence de direct réellement actif et l'absence d'accès au Cron empêchent de valider la transition `upcoming → live → terminé`.

## 5. Fichiers modifiés pour ce jalon

- `backend/database/migrations/017_smartdtm_church_programs.sql` (nouveau)
- `backend/app/Controllers/Admin/ProgramController.php` (nouveau)
- `backend/app/Views/admin/programs/form.php` (nouveau)
- `backend/app/Repositories/ContentRepository.php`
- `backend/app/Repositories/AdminRepository.php`
- `backend/bin/vod-diagnose.php` (contrôles schéma 017 et capacités du worker)
- `backend/public/index.php`
- `backend/app/Views/admin/dashboard.php`
- `backend/app/Views/public/home.php`
- `backend/app/Views/public/program.php` (nouveau)
- `backend/app/Views/public/video.php` (nouveau)
- `backend/public/assets/smartdtm-home.css`
- `backend/tests/church_programs.php` (nouveau)
- `backend/tests/public_home.php`
- `lib/features/home/presentation/screens.dart`

Les autres modifications Git présentes dans ce dépôt précédaient ce jalon; elles ont été conservées.

## 6. Tests et vérifications réellement exécutés

| Vérification | Résultat |
| --- | --- |
| Syntaxe PHP des fichiers principaux modifiés | Passe (`php -l`) |
| `php backend/tests/church_programs.php` | Passe : futur publié sans chaîne, brouillon et locataire isolés |
| `php backend/tests/public_home.php` | Passe |
| `php backend/tests/api_500_routes.php` | Passe |
| `php backend/tests/hosted_replay_policy.php` | Passe |
| `php backend/tests/youtube.php` | Passe |
| Analyse Dart de `screens.dart` | « No issues found! »; le processus sort toutefois avec code 1 à cause d'un fichier de télémétrie Dart inaccessible hors workspace |
| Requêtes HTTP au domaine le 26 novembre depuis cet environnement | Échec DNS `Hôte inconnu`; aucun code HTTP actuel vérifié |
| Publication MP4, lecture Web, Windows, Android | Non exécutées : serveur inaccessible et aucun fichier original accompagné d'une confirmation de droits pour publication |

La commande `dart format` a formaté `screens.dart`, mais a rencontré le même problème de télémétrie après l'écriture.

## 7. Endpoints et statuts de validation

Routes locales ajoutées : `GET /programs/{id}`, `GET /videos/{id}`. Route locale étendue : `GET /api/v1/programs?upcoming=1`. Routes existantes utilisées : `GET /api/v1/replays`, `GET /api/youtube/live`, `GET /api/v1/health`, `GET /api/v1/channels`. Aucune de ces routes n'a reçu de nouvelle réponse HTTP vérifiée sur le serveur pendant ce jalon. Les observations du 26 novembre fournies avant ce travail restent des observations antérieures et ne prouvent pas le déploiement actuel.

## 8. Configuration et diagnostic serveur requis

1. Confirmer que `live.fermekilo6.com` pointe vers l'installation SmartDTM autorisée, identifier sa base et son `tenant_id`, et vérifier qu'elle est isolée de Losambo Connect. Sauvegarder les fichiers et la base.
2. Comparer les versions déployées de `backend/public/index.php` et des classes modifiées à celles du dépôt. Ne pas déployer sur une installation partagée inconnue.
3. Sur une base SmartDTM de test, vérifier les migrations 015, 016 et 017, puis appliquer 017 après revue. Renseigner `SMARTDTM_CHURCH_TENANT_ID`, le fuseau `tenants.timezone`, les chemins privés/publics VOD et les permissions d'écriture.
4. Exécuter `php backend/bin/vod-diagnose.php <tenant_id>` en lecture seule dans l'environnement autorisé. Conserver le nom de base, les colonnes manquantes, les statuts, les raisons d'exclusion et l'existence des fichiers. Vérifier `ffprobe`, `ffmpeg`, `proc_open`, l'espace disque et le Cron de `backend/bin/video-process.php` sans déclencher de traitement massif.
5. Pour les HTTP 500, relever les journaux PHP horodatés et `X-Request-ID` de `GET /` et `GET /api/v1/channels?language=fr`; distinguer schéma, droits SQL et exception du routeur. Aucun correctif distant n'est revendiqué.
6. Pour YouTube, contrôler l'association de la chaîne officielle au même locataire, `last_synced_at`, les dernières lignes `youtube_sync_logs`, l'horaire du Cron, les erreurs et les quotas. Ne modifier ni clé ni synchronisation intensive.

## 9. Recette et retour arrière

- Publier un programme sans YouTube depuis `/admin/programs/create`; vérifier l'API, l'accueil Web, `/programs/{id}` et l'écran Flutter sur Windows et Android. Répéter avec brouillon et annulation pour vérifier l'absence publique.
- Téléverser un MP4 original autorisé; vérifier successivement stockage privé, `pending`, exécution du worker, `ready`, `published`, fichier public, API, page `/videos/{id}`, playlist et lecture complète sur Web, Windows et Android. Vérifier qu'un échec reste visible en administration et ne paraît pas dans le catalogue.
- Pendant un direct officiel réel, contrôler `/api/youtube/live`, l'accueil Web, l'IFrame, le menu Direct Flutter et la disparition de l'étiquette « EN DIRECT » après la fin.
- Refaire `GET /`, `/api/v1/health`, `/api/v1/replays`, `/api/v1/channels?language=fr`, `/api/v1/programs?upcoming=1`, `/api/youtube/live` en enregistrant code, JSON, `X-Request-ID` et heure.
- Retour arrière applicatif : restaurer les fichiers depuis la sauvegarde du déploiement. La migration 017 est additive; conserver les nouvelles données et préparer un retour SQL séparé, évalué sur la base de test, avant tout `NOT NULL` sur `channel_id`. Ne jamais l'appliquer à Losambo Connect.

**Critères d'acceptation non atteints :** aucun programme n'a été publié sur le serveur, aucun MP4 original n'a été lu de bout en bout, aucun direct réel n'a été observé sur Web et Flutter.
