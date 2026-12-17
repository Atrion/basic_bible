#!/usr/bin/env python3
"""Builds assets/versification/tvtms.json.bz2 from STEP Bible's TVTMS table.

    python3 tool/versification/build_versification.py STEP_DIR BIBLE_DATA_DIR [OUT_DIR]

STEP_DIR       a clone of STEPBible-Data (reads Versification/TVTMS*.txt)
BIBLE_DATA_DIR a clone of Atrion/bible-data (reads catalog/production/bibles.json
               and bibles/**/*_usfx.zip, to see which numbering each Bible uses)

TVTMS (Tyndale House, CC BY 4.0) lists, section by section, how the same verse
is numbered in the English (KJV/NRSV), Hebrew, Latin (Vulgate) and Greek (LXX)
traditions. For each non-English tradition this keeps only the rows where the
numbering differs from English, as verse ranges:

    [book, chapter, firstVerse, lastVerse, enBook, enChapter, enFirst, enLast, use]

`use` is 1 when the row may be used to go from the tradition to English, 2 for
English to the tradition, 3 for both. (A Psalm title that a tradition folds into
verse 1 only goes one way. Where TVTMS lists alternatives for the same verses in
one section, the first one is the one used.)

Verse 0 is a Psalm title that English Bibles leave unnumbered. Traditions:
  H Hebrew (MT)   L Latin (Vulgate)   G Greek (LXX)   T Greek, title unnumbered

The "bibles" part says which tradition each downloadable Bible follows, per
book ("*" is every book not listed). The default comes from the Bible's own
verse counts (Psalms 3/9/10, Genesis 32, Joel and Malachi chapters), the same
checks TVTMS uses. Each book is then compared with the KJV-with-Apocrypha in
bible-data (id "kjva", the English reference): the tradition whose rows make
the book's verses land on real English verses, and reach all of them, wins when
it is clearly better. That is how a Bible whose Job, Jeremiah, Tobit or
Baruch follow another numbering than the rest of it is caught. Bibles that are
not listed follow English numbering.

The "title unnumbered" Greek column (T) is derived from the Greek one, because
TVTMS lists only a few Psalms for it. Verses a Bible has past the end of the
English chapter (the Vulgate's longer Tobit and Sirach chapters) are pointed at
the last English verse, so a converted reference never names a verse that does
not exist.

Rebuild it whenever a Bible is added to or changed in bible-data, or STEP
Bible updates TVTMS, then commit the new assets/versification/tvtms.json.bz2
(see docs/versification.md; the tests are in test/features/versification/).
"""
import bz2
import glob
import json
import re
import sys
import zipfile
from pathlib import Path

step = Path(sys.argv[1])
data = Path(sys.argv[2])
out = Path(sys.argv[3] if len(sys.argv) > 3 else 'assets/versification')

# ---- the table ------------------------------------------------------------
tvtms = next((step / 'Versification').glob('TVTMS*.txt'))
lines = tvtms.read_text(encoding='utf-8-sig').split('\n')
start = next(i for i, l in enumerate(lines) if l.startswith('#DataStart(Condensed)'))
end = next(i for i, l in enumerate(lines) if l.startswith('#DataEnd(Condensed)'))

ALIGNMENTS = {'OneToOne', 'SubdividedVerse', 'MergedPrevVerse', 'MergedFollVerse',
              'MergedVerse', 'DuplicateTarget'}
REF = re.compile(r'^([0-9A-Za-z]{3})\.(\d+):([A-Za-z0-9!*.]+)(?:-(?:(\d+):)?([A-Za-z0-9!*.]+))?$')


def column_tradition(name):
    name = name.strip().rstrip('*').strip()
    if name == 'English KJV':
        return 'E'
    if name == 'Hebrew':
        return 'H'
    if name == 'Latin':
        return 'L'
    if name == 'Greek':
        return 'G'
    if name.startswith('BrentonSeparate') and name == 'BrentonSeparate':
        return 'T'
    if name.startswith('GrkTitleSeparate'):
        return 'T'
    return None


def verse_number(token):
    if token.lower().startswith('title'):
        return 0
    m = re.match(r'\d+', token)
    return int(m.group(0)) if m else None


def parse_ref(text):
    """('Gen', chapter, first, last) or None. Cross-chapter ranges are skipped."""
    text = text.strip()
    absent = False
    m = re.match(r'^Absent\s*\[=\s*([^\]]+)\]', text)
    if m:
        text, absent = m.group(1).strip(), True
    elif text.startswith('Absent') or text in ('NoVerse', ''):
        return None
    m = REF.match(text)
    if not m:
        return None
    book, chapter, v1, chapter2, v2 = m.groups()
    if chapter2 and chapter2 != chapter:
        return None
    first = verse_number(v1)
    last = verse_number(v2) if v2 else first
    if first is None or last is None or last < first:
        return None
    return book.upper(), int(chapter), first, last, absent


rows = {'H': {}, 'L': {}, 'G': {}, 'T': {}}
used_t = {k: set() for k in rows}  # per section: tradition ranges already placed
used_e = {k: set() for k in rows}  # per section: English ranges already placed
columns = None
skipped = 0
for line in lines[start + 1:end]:
    cells = line.split('\t')
    head = cells[0].strip()
    if line.startswith('$'):
        columns = [column_tradition(c) for c in cells[1:]]
        for k in rows:
            used_t[k].clear()
            used_e[k].clear()
        continue
    if head == 'BIBLES':
        columns = [column_tradition(c) for c in cells[1:]]
        continue
    if head not in ALIGNMENTS or columns is None or 'E' not in columns:
        continue
    by = {}
    for tradition, cell in zip(columns, cells[1:]):
        if tradition and tradition not in by:
            by[tradition] = cell
    english = parse_ref(by.get('E', ''))
    if not english or english[4]:
        continue
    for tradition in rows:
        cell = by.get(tradition)
        if cell is None:
            continue
        other = parse_ref(cell)
        if not other:
            skipped += 1
            continue
        t_key, e_key = other[:4], english[:4]
        t_len, e_len = t_key[3] - t_key[2] + 1, e_key[3] - e_key[2] + 1
        if t_len >= 10 and t_len > 4 * e_len:
            skipped += 1  # a variant text that adds long passages (Greek Malachi 4:1-35)
            continue
        use = 0
        if not other[4] and t_key not in used_t[tradition]:
            use |= 1
        if e_key not in used_e[tradition]:
            use |= 2
        if not other[4]:
            used_t[tradition].add(t_key)
        used_e[tradition].add(e_key)
        if use and t_key != e_key:
            rows[tradition][t_key + e_key] = rows[tradition].get(t_key + e_key, 0) | use


# ---- Psalms in "title unnumbered" Greek Bibles (Brenton-style) --------------
# TVTMS only lists a few Psalms for that column, so it is derived from the
# Greek one: same chapters, every verse number one lower in the Psalms whose
# title the Greek numbering counts as verse 1.
numbered_title = {k[1] for k in rows['G']
                  if k[0] == 'PSA' and k[4] == 'PSA' and k[2] <= 1 <= k[3] and k[6] == 0 and rows['G'][k] & 1}
rows['T'] = {}
for k, use in rows['G'].items():
    if k[0] != 'PSA' or k[4] != 'PSA':
        continue
    d = 1 if k[1] in numbered_title else 0
    if k[3] - d < 1:
        continue  # the title row itself
    key = (k[0], k[1], max(k[2] - d, 1), k[3] - d, k[4], k[5], max(k[6], 1) if d else k[6], k[7])
    if key[1:4] == key[5:8]:
        continue  # same as English
    rows['T'][key] = rows['T'].get(key, 0) | use
# ---- which Bible follows which tradition -----------------------------------
catalog = json.loads((data / 'catalog/production/bibles.json').read_text(encoding='utf-8'))
by_source = {}
for item in catalog['translations']:
    if isinstance(item, dict):
        by_source[str(item.get('source', {}).get('id', '')).lower()] = item['id']


def verse_counts(xml, book):
    block = re.search(r'<book id="%s".*?(?=<book id=|</usfx>)' % book, xml, re.S)
    counts = {}
    if block:
        for m in re.finditer(r'<c id="(\d+)"\s*/>(.*?)(?=<c id=|$)', block.group(0), re.S):
            counts[int(m.group(1))] = len(re.findall(r'<v id="', m.group(2)))
    return counts


def classify(xml):
    psa, jol, mal, gen = (verse_counts(xml, b) for b in ('PSA', 'JOL', 'MAL', 'GEN'))
    if not psa:
        return None
    hebrew_rest = gen.get(32) == 33 or (len(jol) == 4 and len(mal) == 3)
    greek_rest = len(jol) == 4 and len(mal) == 4 and gen.get(32) == 32
    p3, p4, p9 = psa.get(3), psa.get(4), psa.get(9, 0)
    if p9 >= 38 and p4 == 10:
        return {'*': 'L'}  # Vulgate / Douay numbering throughout
    if p9 >= 38:
        psalms = 'G' if p3 == 9 else 'T'
        rest = 'H' if hebrew_rest else ('G' if greek_rest else 'E')
        return {'*': rest, 'PSA': psalms}
    if p3 == 9:
        rest = 'H' if hebrew_rest else 'E'
        return {'*': rest, 'PSA': 'H'}
    return None  # English numbering




# ---- reading a Bible's verse structure ----------------------------------------
def structure(xml):
    """{book: {chapter: [verse numbers]}} from a USFX document."""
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


def proportional(offset, from_len, start, length):
    if from_len == length:
        return start + offset
    scaled = offset * length // from_len
    return start + (scaled if scaled < length else length - 1)


def index_rows():
    by = {}
    for tradition, table in rows.items():
        for key, use in table.items():
            by.setdefault((tradition, key[0], key[1]), []).append(key + (use,))
    return by


def to_english(by, tradition, book, chapter, verse):
    """The same lookup the app does (VersificationTable.toEnglish)."""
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


# ---- classify every Bible, book by book ---------------------------------------
# The Psalms/Joel/Malachi/Genesis checks above decide the default. Each book is
# then compared with an English Bible that has the Apocrypha (KJV with
# Apocrypha): the tradition whose rows make the book's verses land on real
# English verses (and reach all of them) wins when it is clearly better. That
# catches Bibles whose Apocrypha, Job or Jeremiah follow another numbering than
# the rest of the Bible (Dutch OpenVertaling's Tobit, Brenton's Jeremiah...).
loaded = []
reference = None
for path in sorted(glob.glob(str(data / 'bibles/**/*_usfx.zip'), recursive=True)):
    name = Path(path).name[:-len('_usfx.zip')].lower()
    bible_id = by_source.get(name)
    if not bible_id:
        continue
    try:
        archive = zipfile.ZipFile(path)
        members = [n for n in archive.namelist() if n.lower().endswith('.xml')]
        members.sort(key=lambda n: 'usfx' not in n.lower())
        xml = archive.read(members[0]).decode('utf-8', 'ignore')
    except Exception as error:  # a damaged archive just means English numbering
        print('skipped', path, error)
        continue
    layout = structure(xml)
    loaded.append((bible_id, classify(xml), layout))
    if bible_id == 'kjva':
        reference = layout
if reference is None:
    sys.exit('bible-data has no "kjva" (KJV with Apocrypha); it is the English reference')

index = index_rows()

# Books English prints inside another one (the Letter of Jeremiah is Baruch 6).
COMPANIONS = {'BAR': ('LJE',)}


def fit(layout, book, tradition):
    """How badly [book] fits English numbering when read as [tradition]."""
    wanted = reference[book]
    reached, missed = set(), 0
    for part in (book,) + COMPANIONS.get(book, ()):
        for chapter, verses in layout.get(part, {}).items():
            for verse in verses:
                b, c, v = to_english(index, tradition, part, chapter, verse)
                if v == 0:
                    continue
                if v in wanted.get(c, ()) and b == book:
                    reached.add((c, v))
                else:
                    missed += 1
    total = sum(len(v) for v in wanted.values())
    return missed + total - len(reached)


# Two rounds: the extra rows added for verses past a chapter's end can make a
# different tradition fit a book best, so the choice is made again with them.
tails = 0
for _round in range(2):
    index = index_rows()
    bibles = {}
    for bible_id, base, layout in loaded:
        profile = dict(base) if base else {}
        default = profile.get('*', 'E')
        for book in layout:
            if book not in reference or not layout[book]:
                continue
            current = profile.get(book, default)
            scores = {t: fit(layout, book, t) for t in 'EHLGT'}
            best = min(scores, key=lambda t: (scores[t], t != current))
            if best != current and scores[best] + 5 <= scores[current] and scores[best] * 2 <= scores[current]:
                profile[book] = best
                for part in COMPANIONS.get(book, ()):
                    if part in layout:
                        profile[part] = best
        profile = {k: v for k, v in profile.items() if k == '*' or v != profile.get('*', 'E')}
        if profile:
            profile.setdefault('*', 'E')
            bibles[bible_id] = profile

    # ---- verses beyond the end of the English chapter -------------------------------
    # A tradition (or an edition) with more verses in a chapter than English has:
    # the extra ones are pointed at the last English verse instead of one that does
    # not exist. Only for books that otherwise line up (under 15% such verses) and
    # chapters English has.
    for bible_id, base, layout in loaded:
        profile = bibles.get(bible_id)
        if not profile:
            continue
        for book, chapters in layout.items():
            tradition = profile.get(book, profile.get('*', 'E'))
            if tradition == 'E' or book not in reference:
                continue
            found = []
            for chapter, verses in chapters.items():
                for verse in verses:
                    b, c, v = to_english(index, tradition, book, chapter, verse)
                    english = reference.get(b, {}).get(c)
                    if english and v > english[-1]:
                        found.append((chapter, verse, b, c, english[-1]))
            if not found or len(found) > 0.15 * sum(len(v) for v in chapters.values()):
                continue
            for chapter, verse, b, c, last in found:
                key = (book, chapter, verse, verse, b, c, last, last)
                if key not in rows[tradition]:
                    rows[tradition][key] = 1
                    tails += 1
print('extra rows for verses past the end of the English chapter:', tails)

result = {'v': 1, 'rows': {k: [list(key) + [use] for key, use in sorted(v.items())] for k, v in rows.items()}}
print({k: len(v) for k, v in result['rows'].items()}, 'unusable cells:', skipped)
result['bibles'] = bibles
print(len(bibles), 'Bibles with their own numbering:')
for key, value in sorted(bibles.items()):
    print(' ', key, value)

out.mkdir(parents=True, exist_ok=True)
blob = json.dumps(result, ensure_ascii=False, separators=(',', ':')).encode()
(out / 'tvtms.json.bz2').write_bytes(bz2.compress(blob, 9))
print('wrote', out / 'tvtms.json.bz2', len(blob), '->', (out / 'tvtms.json.bz2').stat().st_size)
