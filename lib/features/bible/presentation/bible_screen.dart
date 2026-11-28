import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app/theme/app_colors.dart';
import '../data/local_bible_store.dart';
import 'notes_screen.dart';
import 'bible_grids.dart';

enum _BiblePage { books, chapters, reader, results, favorites }

class BibleScreen extends StatefulWidget {
  const BibleScreen({
    super.key,
    this.embedded = false,
    this.onOpenNotes,
    this.onAddToNote,
    this.storeFuture,
  });
  final bool embedded;
  final VoidCallback? onOpenNotes;
  final void Function(List<BibleVerse>)? onAddToNote;
  final Future<LocalBibleStore>? storeFuture;
  @override
  State<BibleScreen> createState() => _BibleScreenState();
}

class _BibleScreenState extends State<BibleScreen> {
  late final Future<LocalBibleStore> _opening =
      widget.storeFuture ?? LocalBibleStore.open();
  final TextEditingController _search = TextEditingController();
  LocalBibleStore? _store;
  _BiblePage _page = _BiblePage.books;
  String _translation = 'fraLSG', _book = 'GEN';
  int _chapter = 1;
  double _fontSize = 18;
  List<BibleVerse> _results = const [];
  BibleVerse? _target;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _search.addListener(_searchChanged);
  }

  void _searchChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _search.removeListener(_searchChanged);
    _search.dispose();
    super.dispose();
  }

  void _init(LocalBibleStore store) {
    if (_store != null) return;
    _store = store;
    _translation = store.preference('translation') ?? 'fraLSG';
    if (!store.translations().any((t) => t['code'] == _translation)) {
      _translation = 'fraLSG';
    }
    _book = store.preference('book') ?? 'GEN';
    final books = store.books(_translation);
    if (!books.any((b) => b.code == _book)) _book = books.first.code;
    final max = books.firstWhere((b) => b.code == _book).chapterCount;
    _chapter = (int.tryParse(store.preference('chapter') ?? '') ?? 1).clamp(
      1,
      max,
    );
    _fontSize = (double.tryParse(store.preference('font_size') ?? '') ?? 18)
        .clamp(14, 28);
  }

  List<BibleBook> get _books => _store!.books(_translation);
  BibleBook get _currentBook => _books.firstWhere((b) => b.code == _book);

  void _persistPosition() {
    _store!
      ..setPreference('translation', _translation)
      ..setPreference('book', _book)
      ..setPreference('chapter', '$_chapter');
  }

  void _changeTranslation(String value) {
    if (value == _translation) return;
    final books = _store!.books(value);
    setState(() {
      _translation = value;
      if (!books.any((b) => b.code == _book)) _book = books.first.code;
      _chapter = _chapter.clamp(
        1,
        books.firstWhere((b) => b.code == _book).chapterCount,
      );
      _target = _target == null
          ? null
          : _store!
                .chapter(value, _book, _chapter)
                .where((v) => v.number == _target!.number)
                .firstOrNull;
      _selected.clear();
      if (_page == _BiblePage.results && _search.text.trim().isNotEmpty) {
        _results = _store!.search(value, _search.text.trim());
      }
    });
    _persistPosition();
  }

  void _openBook(BibleBook book) {
    setState(() {
      _book = book.code;
      _page = _BiblePage.chapters;
      _selected.clear();
    });
  }

  void _openChapter(int chapter, {BibleVerse? target}) {
    setState(() {
      _chapter = chapter;
      _page = _BiblePage.reader;
      _target = target;
      _selected.clear();
    });
    _persistPosition();
  }

  void _back() => setState(() {
    _selected.clear();
    _page = switch (_page) {
      _BiblePage.reader => _BiblePage.chapters,
      _BiblePage.chapters ||
      _BiblePage.results ||
      _BiblePage.favorites => _BiblePage.books,
      _BiblePage.books => _BiblePage.books,
    };
  });

  void _find() {
    final query = _search.text.trim();
    if (query.isEmpty) return;
    final match = RegExp(
      r'^(.+?)\s+(\d{1,3})(?::(\d{1,3}))?$',
      caseSensitive: false,
    ).firstMatch(query);
    if (match != null) {
      String normalize(String s) => s
          .toLowerCase()
          .replaceAll(RegExp('[éèêë]'), 'e')
          .replaceAll(RegExp('[àâ]'), 'a')
          .replaceAll(RegExp('[îï]'), 'i')
          .replaceAll(RegExp('[ô]'), 'o')
          .replaceAll(RegExp('[ûü]'), 'u')
          .replaceAll(RegExp(r'[^a-z0-9]'), '');
      const alias = {
        'john': 'JOH',
        'jean': 'JOH',
        'matayo': 'MAT',
        'psaume': 'PSA',
        'psalm': 'PSA',
        'genese': 'GEN',
        'genesis': 'GEN',
      };
      final raw = normalize(match.group(1)!);
      final found = _books
          .where(
            (b) =>
                normalize(b.name) == raw ||
                normalize(b.code) == raw ||
                alias[raw] == b.code,
          )
          .toList();
      if (found.isNotEmpty) {
        final chapter = int.parse(match.group(2)!);
        if (chapter >= 1 && chapter <= found.first.chapterCount) {
          final verseNumber = int.tryParse(match.group(3) ?? '');
          setState(() => _book = found.first.code);
          final target = verseNumber == null
              ? null
              : _store!
                    .chapter(_translation, _book, chapter)
                    .where((v) => v.number == verseNumber)
                    .firstOrNull;
          _openChapter(chapter, target: target);
          if (verseNumber != null && target == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Verset absent de cette traduction.'),
              ),
            );
          }
          return;
        }
      }
    }
    setState(() {
      _results = _store!.search(_translation, query);
      _page = _BiblePage.results;
      _selected.clear();
    });
  }

  void _openVerse(BibleVerse verse) {
    setState(() {
      _translation = verse.translation;
      _book = verse.book;
    });
    _openChapter(verse.chapter, target: verse);
  }

  void _setFontSize(double value) {
    final next = value.clamp(14, 28).toDouble();
    setState(() => _fontSize = next);
    _store!.setPreference('font_size', '$next');
  }

  void _notes() {
    if (widget.onOpenNotes != null) {
      widget.onOpenNotes!();
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const NotesScreen()));
    }
  }

  void _addToNote(List<BibleVerse> verses) {
    if (widget.onAddToNote != null) {
      widget.onAddToNote!(verses);
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => NotesScreen(verses: verses)));
    }
  }

  String _copyText(Iterable<BibleVerse> verses) {
    final selected = verses.toList();
    final text = selected.map((v) => '${v.reference} ${v.text}').join('\n');
    return selected.any((v) => v.translation == 'lin')
        ? '$text\n\nBiblica® Salela na bonsomi Mokanda na Bomoi™ © 2002, 2020 Biblica, Inc. · CC BY-SA 4.0 · https://ebible.org/lin/copyright.htm'
        : text;
  }

  void _license() => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Source et licence'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: SelectableText(_store!.notice(_translation)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );

  Widget _languageSelector() {
    final code = switch (_translation) {
      'fraLSG' => 'FR',
      'lin' => 'LN',
      _ => 'EN',
    };
    return PopupMenuButton<String>(
      key: const Key('bible-language'),
      tooltip: 'Changer de langue',
      onSelected: _changeTranslation,
      itemBuilder: (_) => _store!
          .translations()
          .map(
            (t) => PopupMenuItem(
              value: t['code'],
              child: Text(
                '${switch (t['language']) {
                  'fr' => 'FR',
                  'ln' => 'LN',
                  _ => 'EN',
                }} — ${t['name']}',
              ),
            ),
          )
          .toList(),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, size: 20),
            const SizedBox(width: 6),
            Text(code, style: const TextStyle(fontWeight: FontWeight.w700)),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }

  Widget _searchField() => TextField(
    key: const Key('bible-search'),
    controller: _search,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => _find(),
    decoration: InputDecoration(
      hintText: 'Référence ou mot-clé',
      prefixIcon: const Icon(Icons.search),
      isDense: true,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.premiumGold, width: 1.5),
      ),
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_search.text.isNotEmpty)
            IconButton(
              tooltip: 'Effacer',
              onPressed: () {
                _search.clear();
                setState(() => _page = _BiblePage.books);
              },
              icon: const Icon(Icons.close),
            ),
          IconButton(
            tooltip: 'Rechercher',
            onPressed: _find,
            icon: const Icon(Icons.arrow_forward),
          ),
        ],
      ),
    ),
  );

  Widget _searchAndLanguage() => LayoutBuilder(
    builder: (context, box) {
      final small = box.maxWidth < 350;
      return Flex(
        direction: small ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: small
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (small) _searchField() else Expanded(child: _searchField()),
          SizedBox(width: small ? 0 : 10, height: small ? 8 : 0),
          _languageSelector(),
        ],
      );
    },
  );

  Widget _titlePanel(String title, {String? subtitle}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.deepNavy,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: AppColors.premiumGold)),
        ],
      ],
    ),
  );

  Widget _booksPage() {
    final books = _books;
    final newTestament = books.indexWhere((b) => b.code == 'MAT');
    final split = newTestament < 0 ? books.length : newTestament;
    return ListView(
      key: const ValueKey('bible-books-page'),
      padding: const EdgeInsets.all(16),
      children: [
        _titlePanel('Bible', subtitle: 'Choisissez un livre'),
        const SizedBox(height: 16),
        _searchAndLanguage(),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => setState(() => _page = _BiblePage.favorites),
              icon: const Icon(Icons.bookmark_outline),
              label: const Text('Favoris'),
            ),
            TextButton.icon(
              onPressed: _notes,
              icon: const Icon(Icons.edit_note),
              label: const Text('Notes'),
            ),
            TextButton.icon(
              onPressed: _license,
              icon: const Icon(Icons.info_outline),
              label: const Text('Licence'),
            ),
          ],
        ),
        if (_translation == 'lin')
          const Text(
            'Biblica® Salela na bonsomi Mokanda na Bomoi™ · © 2002, 2020 Biblica, Inc. · CC BY-SA 4.0.',
          ),
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Reprendre la lecture'),
            subtitle: Text('${_currentBook.name} $_chapter'),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () => _openChapter(_chapter),
          ),
        ),
        BibleBookGrid(
          label: 'ANCIEN TESTAMENT',
          books: books.take(split).toList(),
          selectedCode: _book,
          onSelected: _openBook,
        ),
        BibleBookGrid(
          label: 'NOUVEAU TESTAMENT',
          books: books.skip(split).toList(),
          selectedCode: _book,
          onSelected: _openBook,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _chaptersPage() {
    final book = _currentBook;
    return ListView(
      key: ValueKey('chapters-$_translation-$_book'),
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _back,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Bible'),
          ),
        ),
        _titlePanel(book.name, subtitle: '${book.chapterCount} chapitres'),
        const SizedBox(height: 20),
        Text(
          'Choisissez un chapitre',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 14),
        BibleChapterGrid(
          chapterCount: book.chapterCount,
          selectedChapter: _chapter,
          onSelected: _openChapter,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _fontControl() => Row(
    children: [
      IconButton(
        tooltip: 'Réduire le texte',
        onPressed: _fontSize <= 14 ? null : () => _setFontSize(_fontSize - 2),
        icon: const Text('A−'),
      ),
      Expanded(
        child: Slider(
          value: _fontSize,
          min: 14,
          max: 28,
          divisions: 7,
          onChanged: _setFontSize,
        ),
      ),
      IconButton(
        tooltip: 'Agrandir le texte',
        onPressed: _fontSize >= 28 ? null : () => _setFontSize(_fontSize + 2),
        icon: const Text('A+'),
      ),
    ],
  );

  Widget _verseRow(BibleVerse verse) {
    final targeted = _target?.key == verse.key;
    final selected = _selected.contains(verse.key);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primaryContainer
          : targeted
          ? AppColors.premiumGold.withValues(alpha: .18)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: Key('bible-verse-${verse.number}'),
        borderRadius: BorderRadius.circular(8),
        onLongPress: () => setState(() => _selected.add(verse.key)),
        onTap: () {
          if (_selected.isEmpty) {
            _verseActions(verse);
          } else {
            setState(() {
              if (!_selected.add(verse.key)) {
                _selected.remove(verse.key);
              }
            });
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 34,
                child: Text(
                  '${verse.number}',
                  style: TextStyle(
                    fontSize: (_fontSize * .76).clamp(12, 22),
                    fontWeight: FontWeight.w700,
                    color: targeted ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  verse.text,
                  style: TextStyle(fontSize: _fontSize, height: 1.58),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectionBar(List<BibleVerse> verses) => Wrap(
    spacing: 8,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text('${_selected.length} verset(s)'),
      TextButton.icon(
        onPressed: () async => Clipboard.setData(
          ClipboardData(
            text: _copyText(verses.where((v) => _selected.contains(v.key))),
          ),
        ),
        icon: const Icon(Icons.copy),
        label: const Text('Copier'),
      ),
      TextButton.icon(
        onPressed: () {
          for (final v in verses.where((v) => _selected.contains(v.key))) {
            if (!_store!.isFavorite(v)) _store!.toggleFavorite(v);
          }
          setState(() => _selected.clear());
        },
        icon: const Icon(Icons.bookmark_add_outlined),
        label: const Text('Favoris'),
      ),
      TextButton.icon(
        onPressed: () =>
            _addToNote(verses.where((v) => _selected.contains(v.key)).toList()),
        icon: const Icon(Icons.edit_note),
        label: const Text('Ajouter à une note'),
      ),
      TextButton(
        onPressed: () => setState(() => _selected.clear()),
        child: const Text('Annuler'),
      ),
    ],
  );

  Widget _readerPage() {
    final book = _currentBook;
    final verses = _store!.chapter(_translation, _book, _chapter);
    return ListView(
      key: ValueKey('reader-$_translation-$_book-$_chapter'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retour aux chapitres',
              onPressed: _back,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => setState(() => _page = _BiblePage.chapters),
                child: Text(book.name, overflow: TextOverflow.ellipsis),
              ),
            ),
            _languageSelector(),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            '${book.name} $_chapter',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 8),
        if (_translation == 'lin')
          const Text(
            '© 2002, 2020 Biblica, Inc. · CC BY-SA 4.0',
            textAlign: TextAlign.center,
          ),
        _fontControl(),
        if (_target != null)
          Container(
            key: const Key('bible-target-verse'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.premiumGold.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.premiumGold),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _target!.reference,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  _target!.text,
                  style: TextStyle(fontSize: _fontSize, height: 1.5),
                ),
              ],
            ),
          ),
        if (_selected.isNotEmpty) _selectionBar(verses),
        const SizedBox(height: 6),
        for (final verse in verses) _verseRow(verse),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: TextButton.icon(
                onPressed: _chapter > 1
                    ? () => _openChapter(_chapter - 1)
                    : null,
                icon: const Icon(Icons.chevron_left),
                label: Text(
                  _chapter > 1 ? 'Chapitre ${_chapter - 1}' : 'Précédent',
                ),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: _chapter < book.chapterCount
                    ? () => _openChapter(_chapter + 1)
                    : null,
                icon: const Icon(Icons.chevron_right),
                label: Text(
                  _chapter < book.chapterCount
                      ? 'Chapitre ${_chapter + 1}'
                      : 'Suivant',
                ),
              ),
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: _notes,
              icon: const Icon(Icons.edit_note),
              label: const Text('Notes'),
            ),
            TextButton.icon(
              onPressed: _license,
              icon: const Icon(Icons.info_outline),
              label: const Text('Licence'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _resultPage({required bool favorites}) {
    final verses = favorites ? _store!.favorites(_translation) : _results;
    return ListView(
      key: ValueKey(
        favorites ? 'favorites-$_translation' : 'results-$_translation',
      ),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(onPressed: _back, icon: const Icon(Icons.arrow_back)),
            Expanded(
              child: Text(
                favorites ? 'Favoris' : 'Résultats',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (favorites) _languageSelector(),
          ],
        ),
        if (!favorites) ...[const SizedBox(height: 8), _searchAndLanguage()],
        const SizedBox(height: 12),
        Text(
          '${verses.length} passage(s)',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (verses.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Aucun passage trouvé.')),
          ),
        for (final verse in verses)
          ListTile(
            title: Text(verse.reference),
            subtitle: Text(
              verse.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _openVerse(verse),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<LocalBibleStore>(
    future: _opening,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(child: Text('Bible locale indisponible.'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      _init(snapshot.data!);
      final page = switch (_page) {
        _BiblePage.books => _booksPage(),
        _BiblePage.chapters => _chaptersPage(),
        _BiblePage.reader => _readerPage(),
        _BiblePage.results => _resultPage(favorites: false),
        _BiblePage.favorites => _resultPage(favorites: true),
      };
      final content = Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _page == _BiblePage.reader ? 840 : 1040,
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: page,
          ),
        ),
      );
      return widget.embedded
          ? content
          : Scaffold(body: SafeArea(child: content));
    },
  );

  void _verseActions(BibleVerse verse) => showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(verse.reference),
            subtitle: Text(
              verse.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.copy),
            title: const Text('Copier'),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: _copyText([verse])));
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            },
          ),
          ListTile(
            leading: Icon(
              _store!.isFavorite(verse)
                  ? Icons.bookmark
                  : Icons.bookmark_outline,
            ),
            title: const Text('Ajouter ou retirer des favoris'),
            onTap: () {
              _store!.toggleFavorite(verse);
              Navigator.pop(sheetContext);
              setState(() {});
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('Ajouter à une note'),
            onTap: () {
              Navigator.pop(sheetContext);
              _addToNote([verse]);
            },
          ),
        ],
      ),
    ),
  );
}
