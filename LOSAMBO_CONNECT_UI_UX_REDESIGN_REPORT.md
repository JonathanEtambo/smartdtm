# Losambo Connect — identité visuelle et interface

Date : 13 novembre 2026. Intervention centrée sur la présentation Flutter et les ressources graphiques. Les modifications PHP déjà présentes dans le répertoire avant ce jalon n'ont pas été modifiées pour cette refonte.

## Logos fournis

- Le premier fichier joint est utilisé comme **icône d'application** : `assets/branding/icon/losambo_connect_icon.png` (689 × 703 px). `flutter_launcher_icons` a généré les icônes Android, Windows, iOS et Web depuis ce fichier. L'icône Windows effective est `windows/runner/resources/app_icon.ico`.
- Le second fichier joint est utilisé **dans l'application** : `assets/branding/logo/losambo_connect_logo.png` (1959 × 803 px, canal alpha). Le composant historique `ChbpLogo` conserve son nom technique et affiche désormais le logo horizontal dans les en-têtes et l'icône seule dans les petits emplacements.
- `flutter_native_splash` a généré les écrans de démarrage Android, iOS et Web avec l'icône. L'écran Flutter de démarrage affiche le logo horizontal sur fond clair.

## Écrans et design

`TenantConfig`, les localisations et le titre de la fenêtre Windows affichent maintenant « Losambo Connect ». Les identifiants de package et de classe historiques restent inchangés. Les noms éditoriaux des églises et chaînes n'ont pas été renommés.

Le thème existant a été ajusté autour du bleu marine `#091A2A`, du bleu principal `#13283B`, de l'or doux `#D6B56C` et d'un fond clair `#F7F8FA`. Les composants Material 3 et les rayons déjà centralisés sont conservés. L'accueil YouTube remplace son fond dégradé sombre par une surface claire, utilise le logo horizontal, un contenu limité à 920 px et une carte 16:9 pour le premier direct réellement confirmé. Les autres cartes, états vides, erreurs et données continuent de consommer les mêmes modèles et providers.

`MainShell` affiche une navigation inférieure avec libellés sur les largeurs inférieures à 900 px ; à partir de 900 px, il utilise une barre latérale avec les mêmes cinq destinations. Une seule navigation est construite à la fois. Les contenus restent scrollables, les titres des cartes sont limités à deux lignes et les images utilisent `BoxFit.cover` ou `contain` selon leur rôle.

## Préservation fonctionnelle

Cette refonte n'a pas modifié les repositories, providers, appels API, routes PHP, synchronisation, schéma MySQL, filtres YouTube, cache ni moteur de lecture. Les changements de ces fichiers visibles dans `git status` proviennent des travaux précédents sur les directs. Aucun contenu fictif ni accès IPTV n'a été ajouté. Le fonctionnement du direct et de la lecture Windows reste soumis aux diagnostics précédents.

## Vérifications

La génération des icônes et du splash natif s'est terminée avec succès. `dart format` a été appliqué aux écrans et au test widget modifiés. Une analyse statique ciblée de `screens.dart`, `youtube_catalog_screen.dart`, `chbp_logo.dart` et `youtube_test.dart` s'est terminée avec « No issues found! ». `git diff --check` n'a signalé que des avertissements de conversion de fins de ligne, sans erreur de patch.

Le test widget `test/youtube_test.dart` a été adapté pour contrôler la navigation mobile à 320 × 640 et la barre latérale à 1024 × 768. Il n'a pas été exécuté. Aucune compilation Windows/Android ni recette visuelle sur appareil n'a été lancée. Vérifications manuelles recommandées :

```powershell
flutter --no-version-check test --no-pub test/youtube_test.dart
flutter --no-version-check analyze --no-pub
flutter run -d windows --dart-define=APP_ENV=production
flutter run -d android --dart-define=APP_ENV=production
```

Contrôler particulièrement 320, 360, 393, 600, 768, 1024, 1366 et 1920 pixels de large, le texte agrandi, les titres longs, les états vides, les images manquantes et l'absence de débordement. La génération native a également mis à jour les ressources iOS et Web ; les deux plateformes n'ont pas été testées.
