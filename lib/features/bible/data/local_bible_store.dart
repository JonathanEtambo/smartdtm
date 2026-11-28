import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

class BibleBook {
  const BibleBook(this.code, this.name, this.chapterCount);
  final String code;
  final String name;
  final int chapterCount;
}

class BibleVerse {
  const BibleVerse(
    this.translation,
    this.book,
    this.chapter,
    this.number,
    this.text,
    this.bookName,
  );
  final String translation, book, text, bookName;
  final int chapter, number;
  String get reference => '$bookName $chapter:$number';
  String get key => '$translation:$book:$chapter:$number';
}

class BibleNote {
  const BibleNote(
    this.id,
    this.title,
    this.body,
    this.videoId,
    this.updatedAt,
    this.references,
  );
  final int id;
  final String title, body, updatedAt;
  final String? videoId;
  final List<String> references;
}

/// The bundled Bible is read-only; the separate personal database is never
/// replaced during a Bible-asset update.
class LocalBibleStore {
  LocalBibleStore._(this.bible, this.personal);
  final Database bible, personal;
  static Future<LocalBibleStore>? _opening;
  static Future<LocalBibleStore> open() => _opening ??= _open();

  static Future<LocalBibleStore> _open() async {
    final support = await getApplicationSupportDirectory();
    await support.create(recursive: true);
    final target = File(
      '${support.path}${Platform.pathSeparator}smartdtm_bibles.db',
    );
    final stamp = File('${target.path}.sha256');
    final bytes = (await rootBundle.load(
      'assets/bible/losambo_bibles.db',
    )).buffer.asUint8List();
    final hash = sha256.convert(bytes).toString();
    if (!await target.exists() ||
        !await stamp.exists() ||
        await stamp.readAsString() != hash) {
      final pending = File('${target.path}.new');
      await pending.writeAsBytes(bytes, flush: true);
      final check = sqlite3.open(pending.path, mode: OpenMode.readOnly);
      try {
        if (check.select('PRAGMA integrity_check').first.values.first != 'ok' ||
            check.select('PRAGMA user_version').first.values.first != 1) {
          throw StateError('Bundled Bible database is invalid');
        }
      } finally {
        check.dispose();
      }
      final backup = File('${target.path}.previous');
      if (await backup.exists() && !await target.exists()) {
        await backup.rename(target.path);
      }
      if (await backup.exists()) await backup.delete();
      final hadPrevious = await target.exists();
      if (hadPrevious) await target.rename(backup.path);
      try {
        await pending.rename(target.path);
        await stamp.writeAsString(hash, flush: true);
        if (hadPrevious) await backup.delete();
      } catch (_) {
        if (hadPrevious && !await target.exists()) {
          await backup.rename(target.path);
        }
        rethrow;
      }
    }
    return LocalBibleStore.fromFiles(
      target.path,
      '${support.path}${Platform.pathSeparator}smartdtm_notes.db',
    );
  }

  /// Opens the same schema from explicit paths, also useful for local tests.
  factory LocalBibleStore.fromFiles(String biblePath, String personalPath) {
    final bible = sqlite3.open(biblePath, mode: OpenMode.readOnly);
    final personal = sqlite3.open(personalPath);
    personal.execute('PRAGMA foreign_keys=ON');
    personal.execute('BEGIN');
    try {
      personal.execute('''CREATE TABLE IF NOT EXISTS notes (
      id INTEGER PRIMARY KEY, title TEXT NOT NULL DEFAULT '',
      body TEXT NOT NULL DEFAULT '', video_id TEXT,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''');
      personal.execute('''CREATE TABLE IF NOT EXISTS note_verses (
      note_id INTEGER NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
      translation TEXT NOT NULL, book TEXT NOT NULL,
      chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
      PRIMARY KEY(note_id,translation,book,chapter,verse))''');
      personal.execute('''CREATE TABLE IF NOT EXISTS favorites (
      translation TEXT NOT NULL, book TEXT NOT NULL,
      chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
      PRIMARY KEY(translation,book,chapter,verse))''');
      personal.execute(
        'CREATE TABLE IF NOT EXISTS preferences (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      personal.execute('PRAGMA user_version=1');
      personal.execute('COMMIT');
    } catch (_) {
      personal.execute('ROLLBACK');
      personal.dispose();
      bible.dispose();
      rethrow;
    }
    return LocalBibleStore._(bible, personal);
  }

  void close() {
    bible.dispose();
    personal.dispose();
  }

  List<Map<String, String>> translations() => bible
      .select(
        'SELECT code,name,language_code,license FROM translations ORDER BY CASE code WHEN ? THEN 0 WHEN ? THEN 1 ELSE 2 END',
        ['fraLSG', 'lin'],
      )
      .map(
        (r) => {
          'code': r['code'] as String,
          'name': r['name'] as String,
          'language': r['language_code'] as String,
          'license': r['license'] as String,
        },
      )
      .toList();

  String notice(String code) =>
      bible.select('SELECT notice FROM translations WHERE code=?', [
            code,
          ]).first['notice']
          as String;

  List<BibleBook> books(String translation) => bible
      .select(
        'SELECT code,name,chapter_count FROM books WHERE translation_code=? ORDER BY book_order',
        [translation],
      )
      .map(
        (r) => BibleBook(
          r['code'] as String,
          r['name'] as String,
          r['chapter_count'] as int,
        ),
      )
      .toList();

  List<BibleVerse> chapter(
    String translation,
    String book,
    int chapter,
  ) => bible
      .select(
        '''SELECT v.translation_code,v.book_code,v.chapter,v.verse,v.text,b.name
          FROM verses v JOIN books b ON b.translation_code=v.translation_code AND b.code=v.book_code
          WHERE v.translation_code=? AND v.book_code=? AND v.chapter=? ORDER BY v.verse''',
        [translation, book, chapter],
      )
      .map(_verse)
      .toList();

  BibleVerse _verse(Row r) => BibleVerse(
    r['translation_code'] as String,
    r['book_code'] as String,
    r['chapter'] as int,
    r['verse'] as int,
    r['text'] as String,
    r['name'] as String,
  );

  List<BibleVerse> search(String translation, String query) {
    final words = query
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(8)
        .toList();
    if (words.isEmpty) return [];
    try {
      final expression = words
          .map((w) => '"${w.replaceAll('"', '""')}"')
          .join(' AND ');
      return bible
          .select(
            '''SELECT v.translation_code,v.book_code,v.chapter,v.verse,v.text,b.name
          FROM verse_search f JOIN verses v ON v.translation_code=f.translation_code
          AND v.book_code=f.book_code AND v.chapter=f.chapter AND v.verse=f.verse
          JOIN books b ON b.translation_code=v.translation_code AND b.code=v.book_code
          WHERE verse_search MATCH ? AND v.translation_code=? LIMIT 100''',
            [expression, translation],
          )
          .map(_verse)
          .toList();
    } on SqliteException {
      final pattern = '%${words.join(' ')}%';
      return bible
          .select(
            '''SELECT v.translation_code,v.book_code,v.chapter,v.verse,v.text,b.name
          FROM verses v JOIN books b ON b.translation_code=v.translation_code AND b.code=v.book_code
          WHERE v.translation_code=? AND v.text LIKE ? LIMIT 100''',
            [translation, pattern],
          )
          .map(_verse)
          .toList();
    }
  }

  String? preference(String key) {
    final rows = personal.select('SELECT value FROM preferences WHERE key=?', [
      key,
    ]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setPreference(String key, String value) => personal.execute(
    'INSERT INTO preferences(key,value) VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',
    [key, value],
  );

  bool isFavorite(BibleVerse v) => personal.select(
    'SELECT 1 FROM favorites WHERE translation=? AND book=? AND chapter=? AND verse=?',
    [v.translation, v.book, v.chapter, v.number],
  ).isNotEmpty;
  void toggleFavorite(BibleVerse v) {
    final args = [v.translation, v.book, v.chapter, v.number];
    if (isFavorite(v)) {
      personal.execute(
        'DELETE FROM favorites WHERE translation=? AND book=? AND chapter=? AND verse=?',
        args,
      );
    } else {
      personal.execute('INSERT OR IGNORE INTO favorites VALUES(?,?,?,?)', args);
    }
  }

  List<BibleVerse> favorites(String translation) {
    final keys = personal.select(
      'SELECT book,chapter,verse FROM favorites WHERE translation=? ORDER BY book,chapter,verse',
      [translation],
    );
    return keys
        .expand(
          (k) => bible
              .select(
                '''
      SELECT v.translation_code,v.book_code,v.chapter,v.verse,v.text,b.name
      FROM verses v JOIN books b ON b.translation_code=v.translation_code AND b.code=v.book_code
      WHERE v.translation_code=? AND v.book_code=? AND v.chapter=? AND v.verse=?''',
                [translation, k['book'], k['chapter'], k['verse']],
              )
              .map(_verse),
        )
        .toList();
  }

  int createNote({String? videoId}) {
    final now = DateTime.now().toUtc().toIso8601String();
    personal.execute(
      'INSERT INTO notes(title,body,video_id,created_at,updated_at) VALUES(?,?,?,?,?)',
      ['', '', videoId, now, now],
    );
    return personal.lastInsertRowId;
  }

  void saveNote(int id, String title, String body) => personal.execute(
    'UPDATE notes SET title=?,body=?,updated_at=? WHERE id=?',
    [title, body, DateTime.now().toUtc().toIso8601String(), id],
  );
  void deleteNote(int id) =>
      personal.execute('DELETE FROM notes WHERE id=?', [id]);
  void attachVerse(int noteId, BibleVerse v) => personal.execute(
    'INSERT OR IGNORE INTO note_verses VALUES(?,?,?,?,?)',
    [noteId, v.translation, v.book, v.chapter, v.number],
  );
  List<BibleNote> notes({String query = ''}) {
    final rows = personal.select(
      '''SELECT id,title,body,video_id,updated_at FROM notes
        WHERE title LIKE ? OR body LIKE ? ORDER BY updated_at DESC''',
      ['%$query%', '%$query%'],
    );
    return rows.map((r) {
      final refs = personal.select(
        '''SELECT translation,book,chapter,verse
          FROM note_verses WHERE note_id=? ORDER BY book,chapter,verse''',
        [r['id']],
      );
      return BibleNote(
        r['id'] as int,
        r['title'] as String,
        r['body'] as String,
        r['video_id'] as String?,
        r['updated_at'] as String,
        refs
            .map(
              (v) =>
                  '${v['translation']} ${v['book']} ${v['chapter']}:${v['verse']}',
            )
            .toList(),
      );
    }).toList();
  }
}
