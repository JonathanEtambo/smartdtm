"""Build the offline Bible asset from the three unmodified eBible VPL archives.

Usage: python scripts/build_bible_db.py --sources C:/Users/.../Downloads
The generated database is replaced only after validation succeeds.
"""

import argparse
import hashlib
import json
import re
import sqlite3
import zipfile
from html.parser import HTMLParser
from collections import OrderedDict
from pathlib import Path

BOOK_CODES = 'GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SOL ISA JER LAM EZE DAN HOS JOE AMO OBA JON MIC NAH HAB ZEP HAG ZEC MAL MAT MAR LUK JOH ACT ROM 1CO 2CO GAL EPH PHI COL 1TH 2TH 1TI 2TI TIT PHM HEB JAM 1PE 2PE 1JO 2JO 3JO JUD REV'.split()
BOOK_FR = 'Genèse|Exode|Lévitique|Nombres|Deutéronome|Josué|Juges|Ruth|1 Samuel|2 Samuel|1 Rois|2 Rois|1 Chroniques|2 Chroniques|Esdras|Néhémie|Esther|Job|Psaumes|Proverbes|Ecclésiaste|Cantique des cantiques|Ésaïe|Jérémie|Lamentations|Ézéchiel|Daniel|Osée|Joël|Amos|Abdias|Jonas|Michée|Nahum|Habacuc|Sophonie|Aggée|Zacharie|Malachie|Matthieu|Marc|Luc|Jean|Actes|Romains|1 Corinthiens|2 Corinthiens|Galates|Éphésiens|Philippiens|Colossiens|1 Thessaloniciens|2 Thessaloniciens|1 Timothée|2 Timothée|Tite|Philémon|Hébreux|Jacques|1 Pierre|2 Pierre|1 Jean|2 Jean|3 Jean|Jude|Apocalypse'.split('|')
BOOK_EN = 'Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1 Samuel|2 Samuel|1 Kings|2 Kings|1 Chronicles|2 Chronicles|Ezra|Nehemiah|Esther|Job|Psalms|Proverbs|Ecclesiastes|Song of Solomon|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|Mark|Luke|John|Acts|Romans|1 Corinthians|2 Corinthians|Galatians|Ephesians|Philippians|Colossians|1 Thessalonians|2 Thessalonians|1 Timothy|2 Timothy|Titus|Philemon|Hebrews|James|1 Peter|2 Peter|1 John|2 John|3 John|Jude|Revelation'.split('|')
SOURCES = [
    ('fraLSG', 'fr', 'Louis Segond 1910', 'Public Domain', BOOK_FR),
    ('lin', 'ln', 'Biblica® Salela na bonsomi Mokanda na Bomoi™', 'CC BY-SA 4.0', BOOK_FR),
    ('engwebp', 'en', 'World English Bible', 'Public Domain', BOOK_EN),
]
VERSE_RE = re.compile(r'^([1-3]?[A-Z]{2,3}) (\d+):(\d+) (.*)$')


class NoticeText(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []

    def handle_data(self, data):
        if data.strip():
            self.parts.append(data.strip())

    def text(self, html):
        self.feed(html)
        return '\n'.join(self.parts)


def build(source_dir: Path, output: Path):
    for stem, *_ in SOURCES:
        if not (source_dir / f'{stem}_vpl.zip').is_file():
            raise FileNotFoundError(source_dir / f'{stem}_vpl.zip')
    if len(BOOK_FR) != 66 or len(BOOK_EN) != 66:
        raise ValueError('Book-name mapping must contain 66 books')
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_suffix('.db.tmp')
    temporary.unlink(missing_ok=True)
    db = sqlite3.connect(temporary)
    report = []
    try:
        db.executescript('''
            PRAGMA foreign_keys=ON;
            CREATE TABLE translations (
                code TEXT PRIMARY KEY, language_code TEXT NOT NULL,
                name TEXT NOT NULL, source TEXT NOT NULL, license TEXT NOT NULL,
                notice TEXT NOT NULL, archive_sha256 TEXT NOT NULL
            );
            CREATE TABLE books (
                translation_code TEXT NOT NULL REFERENCES translations(code),
                code TEXT NOT NULL, book_order INTEGER NOT NULL,
                name TEXT NOT NULL, chapter_count INTEGER NOT NULL,
                PRIMARY KEY (translation_code, code)
            );
            CREATE TABLE verses (
                translation_code TEXT NOT NULL, book_code TEXT NOT NULL,
                chapter INTEGER NOT NULL, verse INTEGER NOT NULL, text TEXT NOT NULL,
                PRIMARY KEY (translation_code, book_code, chapter, verse),
                FOREIGN KEY (translation_code, book_code) REFERENCES books(translation_code, code)
            ) WITHOUT ROWID;
            CREATE INDEX verses_chapter ON verses(translation_code, book_code, chapter, verse);
        ''')
        for stem, language, title, license_name, names in SOURCES:
            archive = source_dir / f'{stem}_vpl.zip'
            with zipfile.ZipFile(archive) as z:
                data = z.read(f'{stem}_vpl.txt').decode('utf-8-sig', errors='strict')
                about = NoticeText().text(z.read(f'{stem}_about.htm').decode('utf-8-sig', errors='strict'))
            # Keep source text exactly as supplied, excluding only line endings.
            parsed = OrderedDict()
            seen = set()
            for line_number, line in enumerate(data.splitlines(), 1):
                match = VERSE_RE.fullmatch(line)
                if match is None:
                    raise ValueError(f'{stem}: malformed VPL line {line_number}')
                code, chapter, verse, text = match.groups()
                if code not in BOOK_CODES:
                    raise ValueError(f'{stem}: unknown book at line {line_number}')
                key = code, int(chapter), int(verse)
                if key in seen:
                    raise ValueError(f'{stem}: duplicate verse {key}')
                seen.add(key)
                parsed.setdefault(code, []).append((int(chapter), int(verse), text))
            # The source's about page is retained verbatim in the DB as a notice.
            db.execute('INSERT INTO translations VALUES (?,?,?,?,?,?,?)', (
                stem, language, title, 'eBible.org', license_name, about,
                hashlib.sha256(archive.read_bytes()).hexdigest(),
            ))
            for code, rows in parsed.items():
                order = BOOK_CODES.index(code)
                db.execute('INSERT INTO books VALUES (?,?,?,?,?)', (
                    stem, code, order + 1, names[order], max(c for c, _, _ in rows),
                ))
                db.executemany('INSERT INTO verses VALUES (?,?,?,?,?)',
                               ((stem, code, c, v, text) for c, v, text in rows))
            report.append({'translation': stem, 'books': len(parsed),
                           'verses': len(seen), 'archive_sha256': hashlib.sha256(archive.read_bytes()).hexdigest()})
        try:
            db.execute('CREATE VIRTUAL TABLE verse_search USING fts5(translation_code UNINDEXED, book_code UNINDEXED, chapter UNINDEXED, verse UNINDEXED, text, tokenize="unicode61 remove_diacritics 2")')
            db.execute('INSERT INTO verse_search SELECT translation_code,book_code,chapter,verse,text FROM verses')
            search = 'FTS5'
        except sqlite3.OperationalError:
            db.execute('DROP TABLE IF EXISTS verse_search')
            search = 'LIKE'
        db.execute('PRAGMA user_version=1')
        db.commit()
        if db.execute('PRAGMA integrity_check').fetchone()[0] != 'ok':
            raise ValueError('SQLite integrity_check failed')
        if db.execute('PRAGMA foreign_key_check').fetchall():
            raise ValueError('SQLite foreign_key_check failed')
        for item in report:
            actual = db.execute('SELECT count(*) FROM verses WHERE translation_code=?',
                                (item['translation'],)).fetchone()[0]
            if actual != item['verses'] or item['books'] != 66:
                raise ValueError(f'Unexpected count: {item}')
    finally:
        db.close()
    temporary.replace(output)
    report_path = output.with_suffix('.import.json')
    report_path.write_text(json.dumps({'search': search, 'translations': report}, indent=2), encoding='utf-8')
    print(report_path.read_text(encoding='utf-8'))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--sources', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=Path('assets/bible/losambo_bibles.db'))
    arguments = parser.parse_args()
    build(arguments.sources, arguments.output)
