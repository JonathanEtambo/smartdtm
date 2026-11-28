# Rapport d'implémentation SmartDTM

État au 23 novembre 2026. Les statuts ci-dessous distinguent le code présent, les essais réellement exécutés et les services externes encore absents.

## 1. Audit de la copie et état initial

Le projet est une copie Flutter Android/Windows avec backend PHP/MySQL, lecture YouTube via IFrame officiel, stockage SQLite biblique et notes, Riverpod, GoRouter et traductions français/anglais/russe. `pubspec.lock` verrouille les dépendances. Aucun fichier Montserrat n'était présent dans `assets/`. L'API PHP du dépôt contient l'administration, le catalogue public YouTube et des fonctions client en cours de développement. L'authentification existante (`AuthService`) est celle des administrateurs, sans API de compte fidèle. Aucun fichier `backend/.env`, prestataire de paiement, service SMTP SmartDTM, service de notification ou fichier `android/app/google-services.json` n'a été constaté.

Au départ, `git status --short` signalait déjà des modifications dans `android/app/build.gradle.kts`, `backend/.env.example`, `backend/app/Middleware/Permission.php`, `backend/app/Views/layouts/header.php`, `backend/public/index.php`, `ios/Runner.xcodeproj/project.pbxproj`, `lib/features/youtube/presentation/youtube_catalog_screen.dart`, `pubspec.lock`, `pubspec.yaml`, ainsi que des fichiers non suivis dans `backend/app/Controllers/ClientFeaturesController.php`, `backend/app/Repositories/ClientFeaturesRepository.php`, `backend/app/Views/admin/client/`, `backend/database/migrations/013_client_features.sql`, `lib/features/client_features/`, les tests associés et divers rapports. Ces travaux ont été conservés. Le `namespace` et l'`applicationId` Android `com.fraisetech.smartdtv`, ainsi que la nouvelle `MainActivity`, étaient déjà présents et ont été vérifiés.

## 2. Indépendance et identité

L'ancien défaut `https://live.fermekilo6.com` a été retiré de la configuration Flutter, du lecteur intégré et des valeurs par défaut du backend. Les environnements développement et production n'ont plus d'API Flutter par défaut. `SMARTDTM_API_BASE_URL`, `SMARTDTM_YOUTUBE_API_BASE_URL` et `SMARTDTM_PLAYER_ORIGIN` ciblent explicitement une instance SmartDTM. Le catalogue et les services client échouent avec un message de configuration si aucune API n'est fournie. `APP_ENV=local` reste réservé au serveur local. Le modèle `.env.example` backend utilise des hôtes d'exemple et un nom de session SmartDTM ; il ne doit jamais être copié vers une instance Losambo. Les directives SQL historiques `USE chbp` et `CREATE DATABASE chbp` ont été retirées des migrations et seeders de cette copie. La migration 009 ne renseigne plus le flux Losambo. Le seeder 002 crée uniquement un tenant technique SmartDTM en brouillon, sans chaîne fictive.

Les clés principales de préférences, cache de chaînes, cache de rediffusions, position YouTube et langue des sous-titres utilisent `smartdtm.`. Les fichiers SQLite créés sur l'appareil sont `smartdtm_bibles.db` et `smartdtm_notes.db`; l'asset biblique original reste inchangé. Le profil WebView2 Windows utilise `smartdtm_webview2`. Aucun fichier de données ancien n'a été effacé ni migré.

Le nom visible, le manifeste Android, le titre de fenêtre Windows, l'exécutable et les métadonnées Windows, les écrans d'accueil/paramètres, les vues principales du backend et les trois libellés `appName` sont désormais SmartDTM. Les classes Dart, certains identifiants internes du backend et le nom interne du package Dart `chbp_connect` sont conservés pour éviter une migration risquée des imports ; ce nom interne ne définit pas l'identité Android. Les images d'origine sont encore des ressources temporaires, conformément à la consigne de ne pas inventer de logo. Un ancien numéro de support non confirmé a été retiré de l'interface.

## 3. Architecture et typographie

L'architecture existante `lib/core`, `lib/app`, `lib/features` et les repositories sont conservés. Le thème Material 3 central applique Montserrat. `assets/fonts/Montserrat-Variable.ttf` et sa licence OFL sont inclus pour un usage hors connexion. Les graisses 400, 500, 600 et 700 proviennent de la police variable. Aucune autre police n'a été imposée widget par widget.

## 4. Accès invité, authentification et espace My DTM

L'application n'ouvrait pas de connexion au démarrage ; l'accès au catalogue et aux vidéos publiques reste sans compte lorsque l'API SmartDTM est configurée. Le backend ne fournit pas de compte fidèle, de token sécurisé, de renouvellement, de déconnexion fidèle ni de contrôle des favoris par utilisateur. Un direct est bloqué au démarrage du lecteur avec une explication tant que ce service n'existe pas. L'action Favori sur la page vidéo affiche également ce besoin. Il n'y a pas de faux parcours de connexion ni de fausse reprise automatique. My DTM, profil et favoris synchronisés restent à implémenter après définition du modèle de compte. Les notes SQLite restent locales et associées à `videoId`; elles ne sont pas envoyées au backend. L'isolation entre plusieurs comptes sur un même appareil n'est pas encore garantie.

## 5. Page vidéo, lecture et téléchargements

La page YouTube place le titre avant le lecteur, montre la miniature disponible et l'action « Lire la vidéo » avant l'initialisation du WebView, puis la date et les actions Télécharger, Favori, Partager. La description longue a été retirée. Bible et Notes n'apparaissent qu'après l'initialisation du lecteur, avec leur panneau existant. Le lecteur YouTube officiel demeure utilisé sur Android et Windows, sans extraction de flux. Un événement de fin affiche « Relire la vidéo » sous le lecteur et relance la même vidéo à zéro. L'application ne lance pas de vidéo suivante. Les commandes et suggestions natives de YouTube restent sous son contrôle.

L'action Télécharger d'une vidéo du catalogue YouTube est désactivée : aucune copie originale autorisée ni endpoint protégé de téléchargement n'existe. Le stockage public Android (MediaStore) et Windows (Téléchargements), la progression, l'intégrité et la reprise ne sont donc pas implémentés. Ces fonctions nécessitent une source `SMARTDTM_HOSTED` avec droits documentés, un backend authentifié et des fichiers originaux fournis par l'ayant droit.

## 6. Directs, rappels et contributions

Le catalogue actuel distingue les directs actifs, les vidéos et certains directs programmés. La présentation et la validation des trois états, les rediffusions de directs et les rappels locaux/push restent incomplètes. Aucun rappel n'est affiché comme fonctionnel. Le direct exige un compte fidèle côté serveur avant réactivation du visionnage.

La copie contient déjà un écran « Dons et offrandes » et une API retournant `payment_enabled=false`. Elle ne contient ni parcours « Galates 6:6 » / « Offrande » pendant le direct, ni prestataire, ni vérification serveur/webhook. Aucun paiement n'a été simulé ou déclenché. L'interface de paiement ne doit être activée qu'après choix d'un prestataire réel, validation des devises et bénéficiaire, et contrôle serveur des transactions.

## 7. Prières, départements, paramètres et notifications

Le formulaire de prière exige désormais prénom, nom, téléphone/WhatsApp et sujet, avec e-mail et détails facultatifs. Les deux cases demandées sont indépendantes ; même décochées, les demandes restent privées. Le backend valide les champs, limite la fréquence et enregistre les choix dans des colonnes ajoutées par la migration `014_smartdtm_prayer_choices.sql`. La confirmation dit seulement que le serveur a reçu la demande. Aucun envoi vers `eglisedtm@gmail.com` n'est implémenté ; la réponse API indique `email_status=not_configured`. Une configuration SMTP, une file d'envoi et un traitement des échecs restent nécessaires. La base SmartDTM dédiée doit être utilisée.

Les Paramètres actuels proposent langue, thème, données locales, assistance et à propos. La langue de l'interface reste indépendante des traductions bibliques. L'entrée « Rejoindre un département » ouvre maintenant sa page dédiée avec le message demandé « Fonctionnalité prochainement disponible ». My DTM, confidentialité et sécurité et une page de notifications fonctionnelle restent à créer. Aucun bouton de rappel, de suppression de compte ou d'envoi de département fictif n'a été ajouté.

## 8. Fichiers modifiés et migrations

Modifications SmartDTM principales : `lib/core/config/{environment,app_config,tenant_config,tenant_branding_config}.dart`, `lib/core/storage/preferences.dart`, `lib/features/bible/data/local_bible_store.dart`, `lib/features/youtube/{data/youtube_repository.dart,presentation/youtube_player_screen.dart,presentation/youtube_catalog_screen.dart}`, `lib/features/client_features/{data/client_features_repository.dart,presentation/client_features_screens.dart}`, `lib/features/home/presentation/settings_screen.dart`, `lib/features/bible/presentation/notes_screen.dart`, les caches dans `lib/features/channels/data/`, `lib/features/replays/data/` et `lib/features/subtitles/application/`, `lib/app/theme/app_theme.dart`, `lib/l10n/*.arb` et fichiers générés, `android/app/src/main/AndroidManifest.xml`, `windows/CMakeLists.txt`, `windows/runner/{main.cpp,Runner.rc}`, `pubspec.yaml`, `backend/.env.example`, `backend/config/config.php`, `backend/app/{Controllers,Repositories}/ClientFeatures*.php`, les vues backend `backend/app/Views/{auth,layouts,admin/settings,admin/client,admin/replays,public/channels}/`, `backend/database/migrations/*.sql`, `backend/database/seeders/*.sql`, `backend/public/assets/admin.js`, les tests adaptés, les fichiers de police et les deux guides SmartDTM.

La migration `013_client_features.sql` était déjà non suivie à l'ouverture de la tâche. La nouvelle migration additive `014_smartdtm_prayer_choices.sql` ajoute les détails et les deux choix de prière ; elle doit être appliquée **après 013, uniquement sur la base SmartDTM dédiée**. Les migrations historiques de cette copie ont été rendues indépendantes de la base `chbp`. Ces migrations n'ont pas été exécutées sur un serveur. Aucune migration destructive n'a été exécutée. Un schéma additif pour les comptes fidèles, favoris, droits de téléchargement, rappels, paiements et états SMTP devra être conçu sur la base SmartDTM dédiée. Les anciennes notes ne doivent pas être migrées sans procédure de conservation et d'attribution au compte.

## 9. Vérifications et limites

`flutter gen-l10n` : exécuté avec succès. `flutter test --no-pub` : **123 tests réussis sur 123** après mise à jour des tests de navigation, cache et environnement pour l'application actuelle. `php backend/tests/run.php` : **17 tests, 0 échec**. `php backend/tests/client_features.php` : réussi. Cinq vues PHP modifiées ont passé `php -l`. `flutter analyze --no-pub` : **No issues found**. Les tests ciblés des modules YouTube, Paramètres, localisation, navigation, IPTV et responsive ont aussi réussi.

Aucun build Android ou Windows, test sur appareil, essai de réseau réel, paiement, SMTP ou notification n'a été exécuté. L'identité de signature Android release utilise encore la clé de débogage.

Les huit tailles demandées n'ont pas toutes été vérifiées sur appareil. Les tests widget existants de Paramètres parcourent ces tailles, mais ne remplacent pas une validation Android/Windows réelle. L'absence de backend SmartDTM opérationnel empêche la vérification de la lecture publique et des fonctions réseau de bout en bout.

## 10. Informations à fournir et déploiement

Fournir l'URL et les identifiants d'une instance PHP/MySQL SmartDTM distincte, l'origine HTTPS du lecteur, les droits et fichiers des vidéos originales téléchargeables, l'identité et le parcours des comptes fidèles, le logo officiel, les contacts d'assistance et de l'église, le prestataire de paiement, la configuration SMTP, le choix de notifications et la clé de signature Android. Le guide des variables et de la procédure de déploiement est dans [SMARTDTM_CONFIGURATION.md](SMARTDTM_CONFIGURATION.md). Ne pas publier cette copie tant que les contrôles backend, les services externes et les builds Android/Windows n'ont pas été vérifiés.
