import 'dart:io';
import 'package:chbp_connect/features/bible/data/local_bible_store.dart';
import 'package:chbp_connect/features/bible/presentation/bible_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  const biblePath = 'assets/bible/losambo_bibles.db';
  test('bundled Bible has three intact, searchable source editions', () {
    final db = sqlite3.open(biblePath, mode: OpenMode.readOnly);
    try {
      expect(db.select('PRAGMA integrity_check').first.values.first, 'ok');
      final counts = db.select(
        'SELECT translation_code,count(*) AS n FROM verses GROUP BY translation_code',
      );
      expect(
        {for (final r in counts) r['translation_code']: r['n']},
        {'fraLSG': 31170, 'lin': 31169, 'engwebp': 31103},
      );
      for (final translation in ['fraLSG', 'lin', 'engwebp']) {
        expect(
          db.select(
            'SELECT count(*) AS n FROM books WHERE translation_code=?',
            [translation],
          ).first['n'],
          66,
        );
        expect(
          db.select(
            'SELECT text FROM verses WHERE translation_code=? AND book_code=? AND chapter=1 AND verse=1',
            [translation, 'GEN'],
          ),
          hasLength(1),
        );
      }
      expect(
        db.select(
          'SELECT text FROM verses WHERE translation_code=? AND book_code=? AND chapter=17 AND verse=36',
          ['engwebp', 'LUK'],
        ).first['text'],
        '',
      );
      expect(
        db.select(
          'SELECT count(*) AS n FROM verse_search WHERE verse_search MATCH ?',
          ['"beginning"'],
        ).first['n'],
        greaterThan(0),
      );
      expect(
        db.select('SELECT notice FROM translations WHERE code=?', [
          'lin',
        ]).first['notice'],
        contains('CC BY-SA'),
      );
    } finally {
      db.dispose();
    }
  });

  test('personal notes and favorites survive reopening independently', () {
    final temporary = Directory.systemTemp.createTempSync(
      'losambo_bible_test_',
    );
    final notesPath =
        '${temporary.path}${Platform.pathSeparator}losambo_notes.db';
    try {
      final first = LocalBibleStore.fromFiles(biblePath, notesPath);
      final verse = first
          .chapter('fraLSG', 'JOH', 3)
          .firstWhere((v) => v.number == 16);
      final id = first.createNote(videoId: 'video-1');
      first.saveNote(id, 'Prédication', 'Mon observation');
      first.attachVerse(id, verse);
      first.toggleFavorite(verse);
      first.setPreference('translation', 'lin');
      first.close();
      final second = LocalBibleStore.fromFiles(biblePath, notesPath);
      expect(second.preference('translation'), 'lin');
      expect(second.isFavorite(verse), isTrue);
      expect(second.notes().single.title, 'Prédication');
      expect(
        second.notes().single.references,
        contains(verse.key.replaceAll(':', ' ').replaceFirst(' 3 16', ' 3:16')),
      );
      second.deleteNote(id);
      expect(second.notes(), isEmpty);
      second.close();
    } finally {
      temporary.deleteSync(recursive: true);
    }
  });

  testWidgets('Bible reader and direct reference fit mobile and desktop', (
    tester,
  ) async {
    final temporary = Directory.systemTemp.createTempSync('losambo_bible_ui_');
    final notesPath = '${temporary.path}${Platform.pathSeparator}notes.db';
    final store = LocalBibleStore.fromFiles(biblePath, notesPath);
    var notesOpened = 0;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    try {
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpWidget(
        MaterialApp(
          home: BibleScreen(
            storeFuture: Future.value(store),
            onOpenNotes: () => notesOpened++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bible'), findsOneWidget);
      expect(find.byKey(const Key('bible-search')), findsOneWidget);
      expect(find.byKey(const Key('bible-language')), findsOneWidget);
      expect(find.byKey(const Key('bible-book-GEN')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bible-book-GEN')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bible-chapter-1')), findsOneWidget);
      expect(find.byKey(const Key('bible-chapter-50')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bible-chapter-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bible-verse-1')), findsOneWidget);
      expect(find.textContaining('Au commencement'), findsWidgets);
      await tester.tap(find.byTooltip('Agrandir le texte'));
      await tester.pump();
      expect(double.parse(store.preference('font_size')!), greaterThan(18));
      await tester.tap(find.byTooltip('Retour aux chapitres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bible'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notes'));
      expect(notesOpened, 1);
      await tester.tap(find.byKey(const Key('bible-language')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('LN —'));
      await tester.pumpAndSettle();
      expect(store.preference('translation'), 'lin');
      await tester.tap(find.byKey(const Key('bible-language')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('EN —'));
      await tester.pumpAndSettle();
      expect(store.preference('translation'), 'engwebp');
      await tester.tap(find.byKey(const Key('bible-language')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('FR —'));
      await tester.pumpAndSettle();
      expect(store.preference('translation'), 'fraLSG');
      for (final size in [
        const Size(320, 640),
        const Size(360, 800),
        const Size(393, 852),
        const Size(600, 960),
        const Size(768, 1024),
        const Size(1024, 768),
        const Size(1366, 768),
        const Size(1920, 1080),
      ]) {
        tester.view.physicalSize = size;
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Viewport $size');
      }
      await tester.enterText(find.byType(TextField).first, 'Jean 3:16');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Jean 3:16'), findsWidgets);
      expect(find.byKey(const Key('bible-target-verse')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    } finally {
      store.close();
      temporary.deleteSync(recursive: true);
    }
  });

  testWidgets('large text, dark theme and long chapter grid remain usable', (
    tester,
  ) async {
    final temporary = Directory.systemTemp.createTempSync(
      'losambo_bible_dark_',
    );
    final store = LocalBibleStore.fromFiles(
      biblePath,
      '${temporary.path}${Platform.pathSeparator}notes.db',
    );
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: BibleScreen(storeFuture: Future.value(store)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('bible-search')),
        'Psaumes 119',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Psaumes'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bible-chapter-150')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('bible-chapter-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bible-verse-1')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    } finally {
      store.close();
      temporary.deleteSync(recursive: true);
    }
  });

  testWidgets('favorite action and empty keyword result preserve navigation', (
    tester,
  ) async {
    final temporary = Directory.systemTemp.createTempSync(
      'losambo_bible_actions_',
    );
    final store = LocalBibleStore.fromFiles(
      biblePath,
      '${temporary.path}${Platform.pathSeparator}notes.db',
    );
    try {
      await tester.pumpWidget(
        MaterialApp(home: BibleScreen(storeFuture: Future.value(store))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bible-book-GEN')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bible-chapter-1')));
      await tester.pumpAndSettle();
      final verse = store.chapter('fraLSG', 'GEN', 1).first;
      await tester.tap(find.byKey(const Key('bible-verse-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter ou retirer des favoris'));
      await tester.pumpAndSettle();
      expect(store.isFavorite(verse), isTrue);
      await tester.tap(find.byTooltip('Retour aux chapitres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bible'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Favoris'));
      await tester.pumpAndSettle();
      expect(find.text('Genèse 1:1'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back).first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('bible-search')),
        'zzzxxyy-no-result',
      );
      await tester.tap(find.byTooltip('Rechercher'));
      await tester.pumpAndSettle();
      expect(find.text('Aucun passage trouvé.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    } finally {
      store.close();
      temporary.deleteSync(recursive: true);
    }
  });
}
