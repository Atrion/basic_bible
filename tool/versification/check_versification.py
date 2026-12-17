#!/usr/bin/env python3
"""Checks assets/versification/tvtms.json.bz2 against the real Bibles.

    python3 tool/versification/check_versification.py BIBLE_DATA_DIR [TABLE]

For every Bible in bible-data that has its own numbering in the table, each
verse is converted to English with the same lookup the app uses and compared
with the KJV-with-Apocrypha ("kjva", the English reference). Reported per Bible
and book:

  missing   verses that land on a verse English does not have
  unreached English verses nothing maps to (the Bible lacks them, or the
            table moved them)

Chapters English has no counterpart for (the Greek Esther additions, Daniel 13-14,
Ezra-Nehemiah as one book, 3 and 4 Maccabees, Psalm 151) are not counted: the
reader keeps their numbers. Exit status 1 when a book still has more than a few
"missing" verses in chapters English does have.
"""
import bz2
import glob
import json
import re
import sys
import zipfile
from pathlib import Path

data = Path(sys.argv[1])
table = json.loads(bz2.open(sys.argv[2] if len(sys.argv) > 2 else 'assets/versification/tvtms.json.bz2').read())
TOLERANCE = 6  # verses per book a Bible has beyond what English prints

by = {}
for tradition, rows in table['rows'].items():
    for r in rows:
        by.setdefault((tradition, r[0], r[1]), []).append(r)


def proportional(offset, from_len, start, length):
    if from_len == length:
        return start + offset
    scaled = offset * length // from_len
    return start + (scaled if scaled < length else length - 1)


def to_english(tradition, book, chapter, verse):
    if tradition == 'E':
        return book, chapter, verse
    best = None
    for run in by.get((tradition, book, chapter), ()):
        if not run[8] & 1 or verse < run[2] or verse > run[3]:
            continue
        if best is None or run[3] - run[2] < best[3] - best[2]:
            best = run
    if best is None:
        return book, chapter, verse
    return (best[4], best[5],
            proportional(verse - best[2], best[3] - best[2] + 1, best[6], best[7] - best[6] + 1))


def structure(xml):
    result = {}
    for m in re.finditer(r'<book id="([^"]+)"(.*?)(?=<book id=|</usfx>)', xml, re.S):
        chapters, chapter = {}, 0
        for tok in re.finditer(r'<c id="(\d+)"\s*/?>|<v id="([^"]+)"[^>]*>', m.group(2)):
            if tok.group(1):
                chapter = int(tok.group(1))
            else:
                span = re.match(r'(\d+)(?:-(\d+))?', tok.group(2))
                if span:
                    first = int(span.group(1))
                    last = int(span.group(2) or first)
                    chapters.setdefault(chapter, set()).update(range(first, min(last, first + 60) + 1))
        result[m.group(1).upper()] = {c: sorted(v) for c, v in chapters.items()}
    return result


catalog = json.loads((data / 'catalog/production/bibles.json').read_text(encoding='utf-8'))
by_source = {str(i.get('source', {}).get('id', '')).lower(): i['id']
             for i in catalog['translations'] if isinstance(i, dict)}
layouts = {}
for path in sorted(glob.glob(str(data / 'bibles/**/*_usfx.zip'), recursive=True)):
    bible = by_source.get(Path(path).name[:-len('_usfx.zip')].lower())
    if not bible:
        continue
    archive = zipfile.ZipFile(path)
    names = [n for n in archive.namelist() if n.lower().endswith('usfx.xml')]
    if names:
        layouts[bible] = structure(archive.read(names[0]).decode('utf-8', 'ignore'))
reference = layouts.get('kjva') or sys.exit('bible-data has no "kjva"')

failed = 0
for bible, profile in sorted(table['bibles'].items()):
    layout = layouts.get(bible)
    if not layout:
        continue
    print(bible, profile)
    for book, chapters in layout.items():
        tradition = profile.get(book, profile.get('*', 'E'))
        if tradition == 'E' and book not in ('PSA',):
            continue
        wanted = reference.get(book)
        if wanted is None:
            if book in ('ESG', 'DAG', '3MA', '4MA', 'PS2', 'LJE', 'MAN') or book not in reference:
                continue
        missing, reached = 0, set()
        for chapter, verses in chapters.items():
            if wanted and chapter not in wanted:
                continue  # content English prints elsewhere or not at all
            for verse in verses:
                b, c, v = to_english(tradition, book, chapter, verse)
                if v == 0:
                    continue
                if wanted and v in wanted.get(c, ()) and b == book:
                    reached.add((c, v))
                elif b == book or b in reference:
                    if not (b in reference and v in reference[b].get(c, ())):
                        missing += 1
        total = sum(len(v) for v in (wanted or {}).values())
        unreached = total - len(reached)
        flag = ''
        if wanted and missing > TOLERANCE:
            flag = '  <-- CHECK'
            failed += 1
        if missing or unreached > 10:
            print(f'  {book} ({tradition}): missing {missing}, unreached {unreached}{flag}')
print('FAILED' if failed else 'ok', failed)
sys.exit(1 if failed else 0)
