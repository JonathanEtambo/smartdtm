# SmartDTM — traitement vidéo et données de l’application

Date : 26 novembre 2026. **Correctifs locaux préparés ; incident de production non déclaré résolu.** Le domaine, les journaux Hostinger, la base MySQL et les tâches Cron n’étaient pas accessibles depuis cet environnement. Aucune donnée ni fichier de production n’a été modifié.

## 1. Diagnostic de la vidéo bloquée

Le code existant crée une ligne avec `status=processing` et `encoding_status=pending` après réception du fichier privé. Ce couple indique **un upload terminé qui attend le worker**, pas une publication. Le catalogue ne retourne que les vidéos `published`, `ready`, avec média et droits vérifiés, dans la fenêtre de publication et sur une origine MP4/HLS autorisée. Une vidéo `pending`, `running` ou `failed` ne peut donc pas figurer dans `/api/v1/replays`.

**Cause de la vidéo du serveur non confirmée.** Son identifiant, sa ligne MySQL, son fichier original, le dernier Cron et son journal ne sont pas disponibles ici. Le code présentait toutefois un défaut prouvé : un processus interrompu pouvait laisser `encoding_status=running` sans date de début ni reprise sûre. Il n’existait pas de verrou global empêchant plusieurs workers de traiter simultanément des vidéos différentes. L’absence d’exécution Cron ou de FFprobe reste une hypothèse à vérifier sur l’hébergement.

## 2. Corrections PHP et MySQL préparées

- Migration additive `backend/database/migrations/018_smartdtm_video_worker_lifecycle.sql`, après 016 : `encoding_queued_at`, `encoding_started_at`, `encoding_finished_at` et index de récupération. **Non appliquée.**
- L’upload enregistre la date de mise en attente. Le worker verrouille son dossier et, sous MySQL, acquiert un verrou consultatif lié au nom de base. Il ne prend qu’un travail à la fois ; un concurrent répond « verrou occupé ».
- Sous le verrou, un travail `running` démarré depuis plus de quatre heures est remis en attente avant la sélection suivante. Les anciennes lignes `running` sans date de début ne sont **pas** récupérées automatiquement : il faut confirmer l’arrêt de l’ancien processus avant toute intervention manuelle. Le fichier original n’est pas supprimé.
- Le worker enregistre début, fin, erreur, taille et SHA-256 avant `ready` et applique ensuite le statut demandé. Le script CLI distingue travail traité, file vide et verrou occupé ; une erreur fatale donne un code de sortie non nul.
- La page administrative `/admin/replays/{id}/preview` affiche fichier reçu, état de traitement, statut de publication, taille, dates, attente prolongée, cause d’échec et relance après `failed`. Une progression d’upload n’y est pas présentée comme une progression de conversion.
- `vod-diagnose.php` accepte `--list-churches` ou un identifiant confirmé. Il vérifie les colonnes des migrations 015–018, les fichiers privés/publics, les états, les raisons d’exclusion, `proc_open`, FFmpeg/FFprobe, la base active et les codes d’erreur YouTube. Il est en lecture seule, sauf le lancement local des commandes `-version` des binaires.

## 3. Contexte mono-église et informations publiques

- Le dépôt local n’a pas de `backend/.env`, son `SMARTDTM_CHURCH_TENANT_ID` vaut donc `0`. **Ce constat local ne prouve pas la valeur de l’installation Web.** L’observation fournie de la page « Configuration de l’église requise » est cohérente avec un identifiant absent sur cette installation.
- Le nom de base historique `u151793918_live` a été retiré comme valeur implicite. Une connexion MySQL sans base explicitement configurée échoue maintenant ; `/api/v1/health` renvoie une erreur JSON de configuration.
- Sans église configurée, les API publiques échouent avec `CHURCH_NOT_CONFIGURED` (HTTP 503) au lieu de sélectionner arbitrairement le locataire `1`. Avec un identifiant configuré, `tenant_id` transmis par le client ne peut pas le remplacer. YouTube public suit le même identifiant d’église, sans valeur `1` implicite. Les accès administratifs aux informations de l’église contrôlent aussi cette portée.
- L’API `church-contact` retourne désormais l’identifiant, le nom, la description, le logo et les coordonnées réelles. Les administrateurs autorisés peuvent saisir le nom, la description, le logo HTTPS et les coordonnées depuis l’écran de contact. Aucune valeur officielle n’a été inventée ni écrite en base.

## 4. Flutter : vidéos, annonces et église

- L’application n’envoie plus de `tenant_id` arbitraire sur les API des annonces et du contact : le serveur dédié résout l’église. Le sélecteur d’église de l’accueil a été retiré. Les informations publiques de l’église sont affichées sur l’accueil et dans le détail contact ; les erreurs d’annonces et de contact sont visibles.
- Les actions d’annonce `/videos/{id}` ouvrent le détail d’une **rediffusion hébergée** ; les actions de playlist ouvrent le lecteur de playlist VOD. Le lecteur YouTube demeure réservé aux directs dans ces parcours.
- Une erreur HTTP ou réseau VOD ne réaffiche plus silencieusement un ancien cache comme s’il s’agissait du catalogue actuel. L’écran Vidéo distingue une API non configurée, un service indisponible et un catalogue réellement vide.
- Les paramètres de l’application montrent les URL publiques configurées (sans secret) et permettent de tester `health`, `replays` et `youtube/live`, avec code HTTP ou état de connexion.
- `scripts/run_windows.ps1` exigeait déjà les URL explicites. `scripts/build_android.ps1` applique le même contrôle aux builds Android. Un `flutter run -d windows` ou un build Android lancé sans ces définitions ne peut pas recevoir automatiquement les URL de production ; l’écran de diagnostic le signale.

## 5. Directs YouTube

Le dépôt calcule `sync_state=degraded` dès qu’au moins une chaîne officielle active porte un `last_error`, même si `last_synced_at` est récent. Le synchroniseur peut notamment enregistrer `DISCOVERY_QUOTA_EXHAUSTED` après avoir mis à jour les directs déjà connus. **Le code démontre cette possibilité, mais aucun `last_error` de la base réelle n’a été lu** : la cause du `degraded` observé n’est pas confirmée. Un catalogue `/api/youtube/live` vide reste correct s’il n’existe aucun direct confirmé et récent pour l’église configurée. Aucune synchronisation intensive ni modification de clé n’a été effectuée.

## 6. Vérifications exécutées

| Contrôle | Résultat |
| --- | --- |
| `php backend/tests/video_processing.php` | Passe : verrou concurrent, source dangereuse rejetée, ancien travail récupéré, travaux actifs préservés |
| `php backend/tests/client_features.php` | Passe : annonces, contact et isolation des locataires |
| `php backend/tests/api_500_routes.php` | Passe : langue, portée fixe et erreur de configuration |
| `php backend/tests/vod_catalog.php` et `vod_playlists.php` | Passent : filtrage, pagination, publication et isolation |
| `php backend/tests/youtube.php` | 31 tests, zéro échec |
| `flutter test test/client_features_test.dart test/hosted_media_url_test.dart` | 13 tests, tous réussis |
| Analyse Dart des six fichiers Flutter modifiés | Aucune anomalie |
| Garde du script Android avec URL absentes | Passe : arrêt avant le build et message de configuration explicite |
| Syntaxe PHP des fichiers modifiés et `git diff --check` ciblé | Passent |
| `php backend/bin/vod-diagnose.php --list-churches` sur ce poste | Échec attendu : aucune base configurée localement, aucun locataire déduit |
| Accès HTTP et DNS au domaine | Non vérifiables : DNS refusé / hôte inconnu depuis cet environnement |
| FFmpeg et FFprobe locaux | Commandes absentes du `PATH` local ; état du serveur inconnu |
| Build Windows Debug | LNK1168 : exécutable Debug déjà ouvert, fichier verrouillé |
| Build Windows Release (`--no-pub`) | Réussi : `build/windows/x64/runner/Release/smartdtm.exe` généré en 809,7 s ; aucune URL API de production n'a été injectée dans ce build de compilation |
| Build Android Debug (`--no-pub`) | Réussi : `build/app/outputs/flutter-apk/app-debug.apk` généré en 229,8 s ; aucune URL API de production n'a été injectée dans ce build de compilation |
| Lecture Android, MP4 Web et Windows, annonce réelle | Non exécutées avec un serveur opérationnel pendant ce jalon |

## 7. Fichiers changés pendant ce correctif

`backend/database/migrations/018_smartdtm_video_worker_lifecycle.sql`, `backend/app/Services/VideoProcessor.php`, `backend/bin/video-process.php`, `backend/bin/vod-diagnose.php`, `backend/app/Controllers/Admin/ReplayController.php`, `backend/app/Views/admin/replays/preview.php`, `backend/config/config.php`, `backend/app/Services/Database.php`, `backend/public/index.php`, `backend/app/Controllers/ClientFeaturesController.php`, `backend/app/Repositories/ClientFeaturesRepository.php`, `backend/app/Views/admin/client/index.php`, `backend/.env.example`, `backend/tests/video_processing.php`, `backend/tests/client_features.php`, `backend/tests/api_500_routes.php`, `backend/tests/http_route_case.php`, `lib/features/client_features/data/client_features_repository.dart`, `lib/features/client_features/presentation/client_features_screens.dart`, `lib/features/youtube/presentation/youtube_catalog_screen.dart`, `lib/features/replays/data/replay_repositories.dart`, `lib/features/home/presentation/screens.dart`, `lib/features/home/presentation/settings_screen.dart`, `test/client_features_test.dart`, `test/hosted_media_url_test.dart`, `scripts/build_android.ps1`.

Les autres modifications Git présentes ont été conservées. Ni Losambo Connect, ni les comptes, ni les paiements, ni la Bible SQLite, ni les notes locales n’ont été modifiés pendant ce correctif.

## 8. Diagnostic et déploiement sur l’installation autorisée

1. Identifier **d’abord** le document root, le dépôt déployé, la base active et son propriétaire. Sauvegarder fichiers et base. Ne pas appliquer les migrations à `u151793918_live` sur la seule base de son nom ; confirmer qu’il s’agit d’une base SmartDTM isolée de Losambo Connect.
2. Sur cette installation, en lecture seule : `php -v`, `php backend/bin/vod-diagnose.php --list-churches`, puis `php backend/bin/vod-diagnose.php <tenant_id_confirmé>`. Vérifier aussi `command -v ffmpeg`, `command -v ffprobe`, leurs versions et les limites PHP CLI. Relever pour la vidéo concernée `id`, `status`, `encoding_status`, `encoding_error`, dates, taille du fichier privé et nom de base. Ne pas communiquer les identifiants SQL ni la clé YouTube.
3. Vérifier dans Hostinger le Cron existant : commande, utilisateur, version PHP, heure du dernier lancement, code de sortie, stderr, permissions et présence du fichier privé. Résoudre sur **ce serveur** les chemins absolus de PHP CLI et de `backend/bin/video-process.php`, puis utiliser ces chemins vérifiés dans le Cron. Ne jamais invoquer ce script par HTTP.
4. Comparer les fichiers effectivement déployés aux fichiers listés ci-dessus. Arrêter l’ancien Cron et vérifier qu’aucun worker ne tourne avant la mise à jour. Sur une copie de test de la base SmartDTM, confirmer 015, 016 et 017, puis appliquer 018. Déployer ensemble le contrôleur, le worker et la migration 018 ; redémarrer ensuite un Cron unique.
5. Configurer **l’identifiant réel** `SMARTDTM_CHURCH_TENANT_ID`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`, les deux racines vidéo absolues et les chemins FFmpeg/FFprobe confirmés. Vérifier l’association des chaînes YouTube à ce même identifiant. Ne pas réutiliser l’ancienne variable `YOUTUBE_PUBLIC_TENANT_ID` comme preuve de portée.
6. Pour Windows, utiliser `scripts/run_windows.ps1` avec les URL HTTPS SmartDTM validées. Pour Android, utiliser `scripts/build_android.ps1` avec les mêmes URL. Contrôler dans Paramètres → Connexion les origines et les réponses, puis seulement la recette de données réelles.
7. Refaire `GET /api/v1/health`, `/api/v1/church-contact`, `/api/v1/announcements`, `/api/v1/replays?language=fr`, `/api/youtube/live` et `GET /`. Conserver code HTTP, corps JSON, `X-Request-ID` et heure. Publier ensuite un fichier original autorisé, suivre `pending → running → ready → published`, vérifier l’URL MP4, l’API, la playlist et la lecture Web/Windows/Android. Ne pas considérer HTTP 200 avec `data=[]` comme une vidéo publiée.

## 9. Retour arrière et limites

Restaurer les fichiers applicatifs depuis la sauvegarde si la recette échoue, arrêter le nouveau Cron et revenir à la version précédente **sur la seule installation SmartDTM confirmée**. La migration 018 est additive : conserver ses colonnes en attendant une décision explicite plutôt que les supprimer avec des données de traitement. Les tâches anciennes `running` sans date nécessitent un diagnostic manuel ; aucun outil ne les force en `ready`. Aucun MP4 réel, aucune annonce réelle et aucun direct réel n’ont été lus depuis le serveur pendant ce correctif. **Le jalon de bout en bout reste ouvert.**
