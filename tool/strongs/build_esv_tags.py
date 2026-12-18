#!/usr/bin/env python3
"""Builds assets/strongs/esv_tags.json.bz2 from STEP Bible's ESV tagging (TTESV).

    python3 tool/strongs/build_esv_tags.py /tmp/step

TTESV (Tyndale House Cambridge, CC BY-NC 4.0) says which word of the ESV 2011/2016
carries which Strong's number, by the word's position in its verse. It holds NO ESV
text: the ESV belongs to Crossway and is not bundled or downloadable in this app.
The tags only come into use when a reader imports an ESV file of their own (see
lib/src/features/strongs/data/esv_tagger.dart), which is how the licence is met.

Output: {"BOOK": {"chapter.verse": "pos[+pos...]:ID[+ID...];..."}} (a number printed as
digits is "n130:ID+ID" or "n46+00:ID+ID" for 46,500: it is not counted as a word) with book ids as
the app uses them (GEN, EZK ...) and IDs as H7225 / G976.
"""
import bz2, glob, json, re, sys
from pathlib import Path

src = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/step')
out = Path(__file__).resolve().parents[2] / 'assets/strongs/esv_tags.json.bz2'

BOOKS = {
    'Gen': 'GEN', 'Exo': 'EXO', 'Lev': 'LEV', 'Num': 'NUM', 'Deu': 'DEU', 'Jos': 'JOS',
    'Jdg': 'JDG', 'Rut': 'RUT', '1Sa': '1SA', '2Sa': '2SA', '1Ki': '1KI', '2Ki': '2KI',
    '1Ch': '1CH', '2Ch': '2CH', 'Ezr': 'EZR', 'Neh': 'NEH', 'Est': 'EST', 'Job': 'JOB',
    'Psa': 'PSA', 'Pro': 'PRO', 'Ecc': 'ECC', 'Song': 'SNG', 'Isa': 'ISA', 'Jer': 'JER',
    'Lam': 'LAM', 'Ezek': 'EZK', 'Dan': 'DAN', 'Hos': 'HOS', 'Joel': 'JOL', 'Amo': 'AMO',
    'Oba': 'OBA', 'Jon': 'JON', 'Mic': 'MIC', 'Nah': 'NAM', 'Hab': 'HAB', 'Zep': 'ZEP',
    'Hag': 'HAG', 'Zec': 'ZEC', 'Mal': 'MAL', 'Mat': 'MAT', 'Mrk': 'MRK', 'Luk': 'LUK',
    'Jhn': 'JHN', 'Act': 'ACT', 'Rom': 'ROM', '1Co': '1CO', '2Co': '2CO', 'Gal': 'GAL',
    'Eph': 'EPH', 'Php': 'PHP', 'Col': 'COL', '1Th': '1TH', '2Th': '2TH', '1Ti': '1TI',
    '2Ti': '2TI', 'Tit': 'TIT', 'Phm': 'PHM', 'Heb': 'HEB', 'Jas': 'JAS', '1Pe': '1PE',
    '2Pe': '2PE', '1Jn': '1JN', '2Jn': '2JN', '3Jn': '3JN', 'Jud': 'JUD', 'Rev': 'REV',
}
# thousand, ten thousand, hundred (Hebrew and Greek): tag a number printed as digits
COUNT_WORDS = {'H505', 'H3967', 'H7239', 'H7233', 'G5507', 'G5505', 'G3461', 'G1540'}
NUMBER_WORDS = COUNT_WORDS | {
    'H259', 'H8147', 'H7969', 'H702', 'H2568', 'H8337', 'H7651', 'H8083', 'H8672',
    'H6235', 'H6240', 'H6242', 'H7970', 'H705', 'H2572', 'H8346', 'H7657', 'H8084',
    'H8673',
}
NT = set(list(BOOKS.values())[39:])

path = glob.glob(str(src / 'Tagged-Bibles' / 'TTESV*'))[0]
books, skipped, numerals = {}, 0, 0
for line in open(path, encoding='utf-8-sig'):
    if not line.startswith('$'):
        continue
    cols = line.rstrip('\n').split('\t')
    m = re.match(r'^\$(\w+) (\d+):(\d+)', cols[0])
    if not m or m.group(1) not in BOOKS:
        skipped += 1
        continue
    book = BOOKS[m.group(1)]
    prefix = 'G' if book in NT else 'H'
    # (key, ids) in file order. A key is normally a word position ("04", "18+19").
    # But a number the ESV prints as digits ("130 years") is not counted as a word
    # by the file: it is keyed by its own value instead ("130=<03967>+<07970>"),
    # between the positions of the words around it. Those become "n130:..." here.
    keys = []
    for col in cols[1:]:
        pm = re.match(r'^([\d+]+)=(.+)$', col.strip())
        if not pm:
            continue
        ids = [prefix + str(int(n)) for n in re.findall(r'\d+', pm.group(2))]
        if ids:
            keys.append((pm.group(1), ids))
    def last_position(i):
        return max([0] + [q[-1] for q, f in zip(parsed[:i], flags[:i]) if not f])

    parsed = [[int(x) for x in key.split('+')] for key, _ in keys]
    flags = [False] * len(keys)
    # Compound keys first: "46+00" is 46,500 and "1+75" is 1,775 (first group, then
    # the last two digits of the second). Real positions only ever ascend.
    for i, parts in enumerate(parsed):
        if len(parts) > 1:
            following = parsed[i + 1][0] if i + 1 < len(parsed) else None
            flags[i] = (any(x >= y for x, y in zip(parts, parts[1:]))
                        or (following is not None and max(parts) >= following))
            if (following is None and not flags[i]
                    and set(keys[i][1]) & COUNT_WORDS
                    and (parts[-1] - parts[0] > 3
                         or parts[0] <= last_position(i))):
                flags[i] = True  # "1+54" ending a line, tagged thousand/hundred
    # Single keys: a position is below the next real position; a number is not.
    previous = 0
    for i, parts in enumerate(parsed):
        if len(parts) == 1:
            nxt = [parsed[j][0] for j in range(i + 1, len(parsed)) if not flags[j]]
            if nxt:
                flags[i] = parts[0] >= nxt[0]
            else:
                # Last key: a big out-of-sequence value, or a number word such as
                # "seventy-two" far from the words before it, is a number in digits.
                flags[i] = parts[0] - previous > 3 and (
                    parts[0] >= 100 or set(keys[i][1]) <= NUMBER_WORDS)
        if not flags[i]:
            previous = parts[-1]
    items = []
    for (key, ids), numeral in zip(keys, flags):
        if numeral:
            numerals += 1
        items.append(('n' if numeral else '') + key + ':' + '+'.join(ids))
    if items:
        books.setdefault(book, {})[f'{m.group(2)}.{m.group(3)}'] = ';'.join(items)

data = json.dumps(books, ensure_ascii=False, separators=(',', ':')).encode()
out.write_bytes(bz2.compress(data, 9))
print(f'{len(books)} books, {sum(len(v) for v in books.values())} verses, '
      f'{out.stat().st_size} bytes, {skipped} lines skipped, {numerals} numeral tags')
