# Losambo Connect — jalon Player UX

## État précédent

La page proposait une lecture IFrame Android/iOS/macOS après appui, mais l'événement `onReady` ne demandait pas la lecture. Windows ouvrait la vidéo dans le navigateur externe, faute de WebView intégrée.

## Réalisation

- Une affiche bleu marine avec l'icône officielle Losambo Connect et une seule action « Lire la vidéo » précède l'initialisation. Elle disparaît dès la création du lecteur. La pause et le chargement normal ne la réaffichent pas.
- La page garde le titre, l'église, la date éventuelle, la description et le badge « EN DIRECT » seulement pour `broadcast_type=live`. Elle conserve le bouton de retour et un plein écran, et affiche un état d'erreur distinct avec « Réessayer ».
- Android conserve `webview_flutter` et l'IFrame Player API officielle. L'appui initialise la WebView, puis `onReady` appelle `playVideo()`. Le module Android autorise la lecture sans second geste dans la WebView ; si YouTube ou le système bloque malgré tout l'autoplay, l'utilisateur peut agir dans le lecteur officiel.
- Windows utilise `flutter_inappwebview` 6.1.5 et Microsoft Edge WebView2 dans la fenêtre Flutter. Le moteur est créé au premier appui avec un dossier de données dans le répertoire de support de l'application. La même page IFrame et les mêmes événements sont utilisés. L'ID transmis est `youtube_video_id`, validé au format officiel de 11 caractères.
- Les codes IFrame 2, 5, 100, 101, 150 et 153 produisent des explications. Un lien YouTube externe n'apparaît que pour une vidéo privée, supprimée ou interdisant l'intégration. Aucune extraction de flux ni modification des contrôles YouTube.
- La zone vidéo est responsive, proche de 16:9 et haute d'au moins 200 px sur les petits écrans.

## Préparation Windows

Préflight local : Dart 3.8.1, outils Visual Studio C++ présents et WebView2 Runtime installé. `nuget.exe` manquait. `webview_flutter_windows` actuellement disponible exige une version Dart et des outils Visual Studio plus récents ; un seul plugin Windows a donc été retenu.

`scripts/setup_windows_nuget.ps1` récupère NuGet.CommandLine 6.14.3 depuis nuget.org, extrait `NuGet.exe`, vérifie sa signature Authenticode et le place dans `.tools/nuget/` (ignoré par Git). `scripts/run_windows.ps1` ajoute ce dossier au `PATH` pour le processus Flutter et lance l'application. Les dépendances Flutter (`flutter_inappwebview` et `webview_flutter_android`) sont verrouillées dans `pubspec.lock`.

Commandes manuelles depuis la racine du projet :

```powershell
.\scripts\setup_windows_nuget.ps1
.\scripts\run_windows.ps1
```

Le premier build peut encore télécharger des dépendances natives via NuGet ; le réseau doit être disponible. **La compilation native et la lecture réelle sur Windows n'ont pas été exécutées dans ce jalon.** L'intégration est codée et analysée statiquement, mais son fonctionnement natif reste à confirmer.

## Vérifications

- `dart analyze lib/features/youtube/presentation/youtube_player_screen.dart test/youtube_test.dart` : aucune erreur.
- `flutter test test/youtube_test.dart` : 12 tests réussis dans l'état final, y compris le test responsive étendu.
- Le test de l'affiche vérifie le logo, l'action unique, l'absence de bouton externe et l'absence d'exception à 320×640, 360×800, 393×852, 768×1024, 1024×768, 1366×768 et 1920×1080.
- Les tests HTML vérifient l'hôte YouTube, l'origine du client, le démarrage à la position enregistrée, `playVideo()`, l'événement d'autoplay bloqué et le pont JavaScript Windows.

Vérifications manuelles restantes : lancer l'application sur Windows et Android, ouvrir un direct réel et une rediffusion, tester l'appui « Lire », la pause, le plein écran, le redimensionnement Windows, le retour, et une vidéo où l'intégration est interdite. Une vidéo YouTube réelle n'est jamais appelée par les tests unitaires.

## Fichiers de ce jalon

- `lib/features/youtube/presentation/youtube_player_screen.dart`
- `test/youtube_test.dart`
- `pubspec.yaml`, `pubspec.lock`
- `.gitignore`
- `scripts/setup_windows_nuget.ps1`, `scripts/run_windows.ps1`

Les autres changements présents dans l'arbre de travail proviennent des jalons précédents et n'ont pas été repris ici. Le backend PHP, la synchronisation des directs, les tables MySQL, la navigation principale et le catalogue n'ont pas été modifiés dans ce jalon.
