#!/usr/bin/env python3
"""Give each STEP word the Strong's number the KJV used for it, as well as STEP's own.

The KJV is tagged with Strong's original numbers, which give inflected forms their own entry
(G2076 estí "is", G5213 hymín "to you", H3212 yalak) where STEP tags the dictionary headword
(G1510, G4771, H1980). Opening G2076 from the KJV would then find no word in "In this verse".

Run after build_step_data.py, from the repository root:

    python3 tool/strongs/add_kjv_aliases.py

It reads the KJV in assets/bible/kjv.sqlite.gz and the words in assets/strongs/words, and adds
a second copy of the matching word under the KJV number. Safe to run again: copies already
there are skipped.
"""
import bz2
import collections
import gzip
import json
import re
import sqlite3
import tempfile
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORDS = ROOT / 'assets' / 'strongs' / 'words'


def norm_id(sid):
    return sid[0] + str(int(sid[1:]))


def greek_key(text):
    text = unicodedata.normalize('NFD', text.lower())
    text = ''.join(c for c in text if not unicodedata.combining(c))
    text = text.replace('ς', 'σ')
    return re.sub(r'[^α-ω]', '', text).rstrip('ν')


def hebrew_key(text):
    text = unicodedata.normalize('NFD', text)
    return re.sub(r'[^א-ת]', '', text)


def related(a, b):
    """Two Hebrew words that share most of their consonants (yalak / halak, tov / tov)."""
    a, b = set(hebrew_key(a)), set(hebrew_key(b))
    common = len(a & b)
    return common >= 2 and common / min(len(a), len(b)) >= 0.66


def load(name):
    return json.loads(bz2.open(ROOT / 'assets' / 'strongs' / name).read())


lex = {**load('lexicon_h.json.bz2'), **load('lexicon_g.json.bz2')}

with tempfile.NamedTemporaryFile(suffix='.sqlite') as tmp:
    tmp.write(gzip.open(ROOT / 'assets' / 'bible' / 'kjv.sqlite.gz').read())
    tmp.flush()
    db = sqlite3.connect(tmp.name)
    rows = db.execute(
        'select b.id, ch.number, v.number, v.spans from t_verses v '
        'join t_chapters ch on v.chapter_id = ch.id join t_books b on ch.book_id = b.id'
    ).fetchall()

books = {}


def book(bk):
    if bk not in books:
        books[bk] = json.loads(bz2.open(WORDS / f'{bk}.json.bz2').read())
    return books[bk]


# Pass 1: for each KJV number the STEP words lack, count which STEP numbers share its verses.
seen = collections.defaultdict(collections.Counter)
total = collections.Counter()
for bk, ch, vn, spans in rows:
    data = book(bk.upper())['v'].get(f'{ch}.{vn}')
    if not data:
        continue
    present = {w.split('|')[0] for w in data.split(';')}
    for kjv in {norm_id(x) for m in re.finditer(r'"strongs":"([^"]*)"', spans or '')
                for x in re.findall(r'[HG]\d+', m.group(1))}:
        if kjv in present or kjv not in lex:
            continue
        total[kjv] += 1
        for sid in present:
            seen[kjv][sid] += 1

# A Hebrew number maps to the one STEP number that is in nearly every verse that has it.
hebrew_alias = {}
for kjv, counts in seen.items():
    if kjv[0] != 'H' or total[kjv] < 3:
        continue
    sid, hits = counts.most_common(1)[0]
    others = counts.most_common(2)
    if sid[0] == 'H' and hits / total[kjv] >= 0.85 and (len(others) < 2 or others[1][1] < hits * 0.9):
        if lex.get(sid) and related(lex[kjv]['w'], lex[sid]['w']):
            hebrew_alias[kjv] = sid

# A number Strong built on another ("a future form of G1510", "from G757") maps to that one
# when the other is in nearly every verse that has it.
linked_alias = {}
for kjv, counts in seen.items():
    if kjv in hebrew_alias or total[kjv] < 3:
        continue
    refs = [norm_id(r) for r in re.findall(r'\{([HG]\d+)\}', lex[kjv].get('d') or '')]
    best = max((r for r in refs if r[0] == kjv[0]), key=lambda r: counts[r], default=None)
    if best and counts[best] / total[kjv] >= 0.8:
        linked_alias[kjv] = best

# KJV numbers that STEP always writes under a sibling number (checked against every verse that
# has them: the STEP word is present in 70-100% of the verses where the KJV tag is missing).
MANUAL_ALIAS = {
    'G4483': 'G2046',   # ῥέω "spoken" -> ἐρέω
    'G3415': 'G3403',   # μνάομαι -> μιμνήσκω
    'G2909': 'G2908',   # κρείττων -> κρεῖσσον
    'G4053': 'G4055',   # περισσός -> περισσότερος
    'G1636': 'G1638',   # ἐλαία -> ἐλαιών
    'G2036': 'G3004',   # ἔπω -> λέγω
    'G1492': 'G2396',   # εἴδω -> ἴδε "behold"
    'H2004': 'H9039',   # הֵן "they (f)" written as a suffix
    'H2007': 'H9039',
    'H1992': 'H9038',   # הֵם "they" written as a suffix
    'H2895': 'H2896',   # טוֹב
    'H1123': 'H1247',   # בֵּן -> Aramaic בַּר "son"
}
for _kjv, _sid in MANUAL_ALIAS.items():
    if _kjv in lex:
        linked_alias[_kjv] = _sid

added = collections.Counter()
for bk, ch, vn, spans in rows:
    data = book(bk.upper())['v'].get(f'{ch}.{vn}')
    if not data and not re.search(r'"strongs":"[HG]', spans or ''):
        continue
    # A verse STEP's text lacks altogether (Joshua 21:36-37) still gets the KJV's numbers, unparsed.
    words = data.split(';') if data else []
    present = {w.split('|')[0] for w in words}
    extra = []
    wanted = collections.Counter(norm_id(x) for m in re.finditer(r'"strongs":"([^"]*)"', spans or '')
                                 for x in re.findall(r'[HG]\d+', m.group(1)))
    for kjv in sorted(wanted):
        if kjv in present or kjv not in lex:
            continue
        found = []
        if kjv[0] == 'G':
            lemma = greek_key(lex[kjv]['w'])
            for w in words:
                form = w.split('|')[1]
                if lemma and greek_key(form) == lemma:
                    found.append(w)
        if not found and kjv in hebrew_alias:
            found = [w for w in words if w.split('|')[0] == hebrew_alias[kjv]]
        if not found and kjv in linked_alias:
            found = [w for w in words if w.split('|')[0] == linked_alias[kjv]]
            if kjv[0] == 'G':  # several forms of the headword: prefer the one that starts alike
                lemma = greek_key(lex[kjv]['w'])[:2]
                found.sort(key=lambda w: greek_key(w.split('|')[1])[:2] != lemma)
        if not found and kjv[0] == 'G':
            # STEP's own extra Greek numbers (G6xxx, Abbott-Smith words Strong's lacks: ἀμφιβάλλω "cast
            # around" for the KJV's βάλλω) have no dictionary entry here; take the one whose form contains
            # the KJV word's stem.
            stem = greek_key(lex[kjv]['w'])[:-2]
            if len(stem) >= 3:
                orphans = [w for w in words if int(w.split('|')[0][1:]) >= 6000 and w[0] == 'G' and stem in greek_key(w.split('|')[1])]
                if len(orphans) == 1:
                    found = orphans
                    added['orphan'] += 1
        if not found and lex[kjv].get('w'):
            # STEP's text has no such word (the KJV follows a different Greek or Hebrew text, or STEP
            # numbers it another way). The KJV still tags it, so list the dictionary form, unparsed.
            parts_new = '|'.join([kjv, lex[kjv]['w'], lex[kjv].get('t') or '', ''])
            extra.append(parts_new)
            added['fallback'] += 1
            continue
        for w in found[:wanted[kjv]]:  # as many words as the KJV tagged
            parts = w.split('|')
            extra.append('|'.join([kjv] + parts[1:]))
            added[kjv[0]] += 1
    if extra:
        book(bk.upper())['v'][f'{ch}.{vn}'] = ';'.join(words + extra)

for bk, data in books.items():
    text = json.dumps(data, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    (WORDS / f'{bk}.json.bz2').write_bytes(bz2.compress(text, 9))

print('hebrew aliases:', len(hebrew_alias), dict(list(hebrew_alias.items())[:12]))
print('linked aliases:', len(linked_alias), dict(list(linked_alias.items())[:15]))
print('words added:', dict(added))
