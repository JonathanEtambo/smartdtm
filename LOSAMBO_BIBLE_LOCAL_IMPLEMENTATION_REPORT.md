# Losambo Connect — Bible et notes locales

## Navigation et préservation

Le menu principal conserve cinq entrées : Accueil, Direct, Vidéo, **Bible**, Paramètre. Le quatrième emplacement utilise une icône de livre sur Android et dans la barre latérale Windows. L'écran Bible est initialisé à sa première ouverture, puis conservé dans l'`IndexedStack`. Les écrans, repositories et associations des églises restent présents ; les cartes de chaînes de l'accueil et les parcours du catalogue continuent d'ouvrir `YoutubeChannelScreen`.

Le backend PHP, MySQL, les endpoints, la synchronisation YouTube et les anciennes données IPTV n'ont pas été modifiés dans ce jalon.

## Sources et droits

Les trois archives fournies dans `C:\Users\jodzo\Downloads` ont été lues directement par `scripts/build_bible_db.py`. Chaque archive contient `*_vpl.txt`, XML, SQL, une notice `*_about.htm`, une feuille CSS et une signature. Le VPL est en UTF-8 ; les lignes contiennent `CODE LIVRE chapitre:verset texte`. Chaque édition fournit 66 livres, mais les références et nombres de versets ne sont pas supposés identiques. Une ligne `LUK 17:36` vide dans l'édition anglaise a été conservée sans texte inventé.

| Édition | Licence vérifiée | Livres | Lignes de versets |
|---|---|---:|---:|
| Louis Segond 1910 (`fraLSG`) | Domaine public | 66 | 31 170 |
| Biblica® Salela na bonsomi Mokanda na Bomoi™ (`lin`) | CC BY-SA 4.0, notice Biblica et marque conservées | 66 | 31 169 |
| World English Bible (`engwebp`) | Domaine public, nom protégé comme marque pour les copies fidèles | 66 | 31 103 |

La notice complète de chaque archive est conservée dans la table `translations` et accessible par « Licence » dans l'application. Pour le lingala, le nom, le copyright © 2002, 2020 Biblica, Inc. et CC BY-SA 4.0 sont visibles dans la page de lecture ; la copie de versets ajoute cette attribution. Les textes des versets ne sont pas modifiés. Sources officielles : [notice Biblica](https://ebible.org/lin/copyright.htm), [Louis Segond](https://www.ebible.org/find/details.php?id=fraLSG), [World English Bible](https://www.ebible.org/find/details.php?id=engwebp).

## Base biblique et convertisseur

Le script produit `assets/bible/losambo_bibles.db` (47 386 624 octets) et `assets/bible/losambo_bibles.import.json`. Il valide les références, les doublons, les 66 livres par édition, les comptes, les clés étrangères et `PRAGMA integrity_check` avant de remplacer l'asset. Les SHA-256 des archives figurent dans le rapport JSON. La base contient `translations`, `books`, `verses`, des index de chapitre et `verse_search` FTS5. La recherche revient à `LIKE` si FTS5 n'est pas disponible sur la plateforme.

Régénération, depuis la racine du projet :

```powershell
python scripts/build_bible_db.py --sources 'C:\Users\jodzo\Downloads'
```

Au premier accès, Flutter copie l'asset après vérification de son hash et de l'intégrité de SQLite vers le répertoire de support de l'application, puis l'ouvre en lecture seule. Une nouvelle version de l'asset remplace seulement `losambo_bibles.db` ; elle ne touche pas aux données personnelles.

## Bible et notes dans Flutter

Le module Bible permet de choisir traduction, livre et chapitre ; de parcourir les chapitres ; de chercher des références (`Jean 3:16`, `John 3:16`, `Matayo 5:1`, `Psaume 23`) et des mots-clés ; de sélectionner plusieurs versets, copier, marquer des favoris et associer les références à une note. La traduction, le livre, le chapitre et la taille du texte sont mémorisés localement. Les résultats et références s'ouvrent dans le chapitre avec le verset ciblé affiché.

`losambo_notes.db`, base séparée et créée uniquement dans le répertoire privé de l'application, contient `notes`, `note_verses`, `favorites` et `preferences`. Les créations de tables sont non destructives et transactionnelles. Le bloc-notes offre création, modification, suppression confirmée, recherche, association à un ou plusieurs versets ou à une vidéo, enregistrement après 700 ms d'inactivité, à la fermeture et au passage en arrière-plan, ainsi que partage/export TXT et PDF. Aucune note ni requête biblique ne part vers PHP ou MySQL.

Sur la page vidéo, les actions Bible et Notes ouvrent un panneau latéral sur grand écran et un panneau sous le lecteur sur petit écran. Le lecteur reste dans la même page et dans la même branche de mise en page lorsque le panneau s'ouvre ou change d'onglet. Le plein écran YouTube et les restrictions de lecture de la plateforme restent applicables.

## Bibliothèques et fichiers

`sqlite3` et `sqlite3_flutter_libs` fournissent SQLite local Android/Windows. `pdf` et `share_plus` servent à l'exportation ; `path_provider` et `crypto` étaient déjà présents. `pubspec.lock` et les fichiers générés de plugins ont été mis à jour par `pub get`. L'ajout de `pdf` a résolu sa dépendance `image` à 4.5.4 dans le verrouillage ; les outils graphiques existants n'ont pas été exécutés pendant ce jalon.

Fichiers nouveaux ou modifiés pour ce jalon : `scripts/build_bible_db.py`, `assets/bible/`, `lib/features/bible/data/local_bible_store.dart`, `lib/features/bible/presentation/bible_screen.dart`, `lib/features/bible/presentation/notes_screen.dart`, `lib/features/home/presentation/screens.dart`, `lib/features/youtube/presentation/youtube_player_screen.dart`, `pubspec.yaml`, `pubspec.lock`, les fichiers de registrants Flutter générés, `test/bible_local_test.dart` et `test/youtube_test.dart`.

## Vérifications réalisées et restantes

- Import réel des trois archives : **93 442** lignes, intégrité SQLite et FTS5 vérifiés.
- Analyse Dart ciblée de la Bible, du lecteur et du menu principal : aucune erreur.
- `flutter test test/bible_local_test.dart test/youtube_test.dart --no-pub` : **15 tests réussis**. Ils couvrent les comptes, la recherche, la notice lingala, les notes/favoris persistants après réouverture, le lecteur Bible à huit tailles de 320×640 à 1920×1080, la référence `Jean 3:16`, la navigation et les tests YouTube existants.
- `flutter test test/localization_and_data_test.dart --no-pub` : **4 tests réussis**.

Non réalisés : compilation native Android et Windows, lecture d'un direct réel tout en saisissant une note, vérification visuelle du panneau sur appareil, partage TXT/PDF via les feuilles de partage natives et comportement de FTS5 sur chaque appareil. La conservation de l'instance WebView lors d'un changement de taille franchissant le seuil mobile/desktop reste à vérifier. Le VPL lingala ne fournit pas de noms de livres localisés ; l'interface utilise les noms français pour cette édition et accepte notamment l'alias `Matayo`.
