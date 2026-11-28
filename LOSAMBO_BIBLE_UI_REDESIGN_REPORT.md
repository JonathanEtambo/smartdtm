# Losambo Connect — refonte UI/UX du module Bible

## Avant et après

L'ancien écran Bible présentait sur une seule page le choix de traduction, deux listes déroulantes Livre/Chapitre, la recherche et les versets. La nouvelle interface suit trois étapes : **livres → chapitres → lecture**. Elle garde un accès direct à la recherche, aux favoris, aux notes et aux licences.

## En-tête et langue

La page des livres ouvre sur un titre bleu marine « Bible ». La recherche « Référence ou mot-clé » se place à gauche et le sélecteur compact FR/LN/EN à droite lorsque la largeur le permet. Sous 350 px, ils passent sur deux lignes. Le sélecteur est alimenté par les trois traductions réellement présentes dans SQLite et conserve la référence si elle existe dans la nouvelle édition. Le changement est mémorisé dans les préférences personnelles locales ; il n'ouvre pas une nouvelle base et ne provoque aucun appel HTTP. Le champ de recherche existant garde sa recherche par référence et mots-clés, le moteur FTS5 et son repli SQLite ; seule sa présentation a changé. Un bouton efface la saisie.

## Livres et chapitres

Les livres sont affichés en petites cartes rectangulaires avec interaction tactile et survol. Leur ordre vient de SQLite. La séparation Ancien/Nouveau Testament est calculée à partir de la position du livre `MAT` dans l'édition disponible et les compteurs proviennent des listes chargées, sans fixer 39/27 dans l'interface. Le nombre de colonnes dépend de la largeur et de l'échelle du texte système. Les noms longs peuvent occuper deux lignes.

Un livre ouvre une grille de carrés numérotés. Le nombre de chapitres vient du champ `chapter_count` de SQLite. La grille défile pour les livres longs, conserve une zone tactile confortable et affiche l'état sélectionné. Les flèches et titres permettent de revenir aux livres ou aux chapitres.

## Lecture

Le texte est centré dans une largeur maximale de 840 px sur grand écran. Les versets sont présentés en lignes proches d'un livre numérique, avec numéro distinct, interligne confortable et sans grandes cartes répétitives. Le réglage `A− / curseur / A+` est enregistré dans la préférence `font_size` déjà existante. Les passages recherchés, dont `Jean 3:16`, ouvrent le chapitre correspondant et affichent le verset ciblé dans un encadré discret, en plus de sa mise en évidence dans la liste.

Les gestes et actions existants restent accessibles : verset unique ou sélection multiple, copie avec attribution lingala, favoris, ajout à une note, accès aux notes, recherche et navigation précédent/suivant. Le nom du livre dans l'en-tête ramène à la grille des chapitres. Une transition de fondu de 160 ms accompagne les changements de vue.

## Composants et fichiers

- `lib/features/bible/presentation/bible_screen.dart` : parcours, en-tête, recherche, lecture et interactions existantes réorganisés.
- `lib/features/bible/presentation/bible_grids.dart` : composants réutilisables `BibleBookGrid` et `BibleChapterGrid`.
- `test/bible_local_test.dart` : tests widget de la nouvelle navigation et des états visuels, ajoutés aux tests SQLite existants.
- `LOSAMBO_BIBLE_UI_REDESIGN_REPORT.md` : ce rapport.

Les autres modifications déjà présentes dans l'arbre de travail proviennent des jalons antérieurs. Ce jalon n'a modifié ni `backend/`, ni le lecteur vidéo, ni les notes, favoris ou migrations SQLite, ni `scripts/build_bible_db.py`, ni `assets/bible/losambo_bibles.db` et ses textes/licences.

## Vérifications exécutées

- `dart analyze lib/features/bible/presentation test/bible_local_test.dart` : aucune anomalie.
- `flutter test test/bible_local_test.dart test/youtube_test.dart test/localization_and_data_test.dart --no-pub` : **21 tests réussis**.
- Les tests widget vérifient la recherche en haut, le sélecteur de langue, FR → LN → EN → FR, les grilles, la sélection d'un livre et d'un chapitre, la lecture des vrais versets SQLite, la taille de texte et sa préférence, `Jean 3:16`, les favoris, l'accès aux notes, le retour, un résultat vide, le mode sombre, le texte système agrandi et un livre de 150 chapitres.
- Contrôles de contraintes Flutter aux tailles 320×640, 360×800, 393×852, 600×960, 768×1024, 1024×768, 1366×768 et 1920×1080 dans le test de présentation.

## Vérifications restantes

Aucune compilation native Android/Windows n'a été lancée. Une vérification visuelle sur ces deux plateformes reste utile pour le clavier ouvert, le survol Windows, le rendu des noms longs dans toutes les traductions et les changements de largeur pendant une lecture en cours. Les tests ne remplacent pas un contrôle réel du contraste et des gestes sur appareil.
