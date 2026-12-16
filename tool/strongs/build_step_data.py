#!/usr/bin/env python3
"""Adds STEPBible (Tyndale House, CC BY 4.0) study data to assets/strongs/.

    git clone --depth 1 https://github.com/STEPBible/STEPBible-Data /tmp/step
    python3 tool/strongs/build_step_data.py /tmp/step

Run tool/strongs/build_strongs_lexicon.py first (it writes the base lexicon,
which this script enriches). Outputs, all bzip2-compressed JSON in assets/strongs/:

  lexicon_h / lexicon_g .json.bz2   + g modern gloss, a Abbott-Smith definition
                                    (Greek, public domain), m part of speech
  words/<BOOK>.json.bz2             per-verse words (TAHOT Hebrew OT, TAGNT Greek
                                    NT, the KJV/TR text), one file per book
  names.json.bz2                    people and places (TIPNR)

Everything is bzip2-compressed JSON, read in the app with the archive package.

Licensing: the Hebrew "brief lexicon" definitions in TBESH are an abridged BDB
supplied by Online Bible, for which STEP says permission is needed, so only the
STEP gloss, form and morphology are taken from it. The Greek definitions are
Abbott-Smith (1922), public domain. TFLSJ (full LSJ) is not used.
"""
import bz2, html, json, re, sys
from pathlib import Path

src = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/step')
out_dir = Path(__file__).resolve().parents[2] / 'assets/strongs'
lex = {}
for letter in 'hg':
    lex.update(json.loads(bz2.decompress((out_dir / f'lexicon_{letter}.json.bz2').read_bytes())))

total = 0


def write(name, obj):
    global total
    raw = json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode()
    path = out_dir / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bz2.compress(raw, 9))
    total += path.stat().st_size
    return len(raw)


def read(pattern):
    path = next(src.glob(pattern))
    return path.read_text(encoding='utf-8-sig').splitlines()


def tag_free(t, limit=None):
    t = re.sub(r'<BR\s*/?>', '\n', t, flags=re.I)
    t = re.sub(r'<ref=[^>]*>(.*?)</ref>', r'\1', t)
    t = re.sub(r'<[^>]+>', '', t)
    t = html.unescape(t)
    t = re.sub(r'[ \t]+', ' ', t)
    t = re.sub(r'\s*\n\s*', '\n', t).strip()
    t = re.sub(r'\s*\(AS\)\s*$', '', t)
    # Abbott-Smith marks indentation with leading "__" pairs.
    t = re.sub(r'^(?:__)+', lambda m: '    ' * (len(m.group(0)) // 2), t, flags=re.M)
    if limit and len(t) > limit:
        cut = t[:limit]
        end = max(cut.rfind('. '), cut.rfind('\n'), cut.rfind('; '))
        t = (cut[:end + 1] if end > limit * 0.5 else cut.rstrip()) + ' …'
    return t


# ---- morphology code tables -------------------------------------------------
def code_tables(pattern):
    brief, full = {}, {}
    lines = read(pattern)
    in_full = False
    for line in lines:
        if line.startswith('FULL MORPHOLOGY CODES'):
            in_full = True
            continue
        cols = line.split('\t')
        if in_full:
            if len(cols) >= 2 and re.match(r'^[A-Za-z]', cols[0]) and 'Function=' in cols[1]:
                full[cols[0].strip()] = cols[1]
        elif len(cols) >= 3 and re.match(r'^[HAGN]:', cols[0]):
            brief[cols[0].strip()] = cols[2].strip()
    return brief, full


def expand_full(text):
    # "Function=Verb ; Stem=Qal (hence Action=Simple; Voice=Active); Form=Perfect ..."
    text = re.sub(r'\(hence [^)]*\)', '', text)
    parts = []
    for part in re.split(r'\s*;\s*', text):
        if '=' in part:
            part = part.split('=', 1)[1]
        part = part.strip()
        if part:
            parts.append(part)
    return ' · '.join(parts)


TYPOS = {'Intjection': 'Interjection', 'Interogative': 'Interrogative',
         'DemonstrativePronoun': 'Demonstrative Pronoun'}


def fix_typos(text):
    for wrong, right in TYPOS.items():
        text = text.replace(wrong, right)
    return text


def lookup_code(code, table):
    """Expands one brief code; tries shorter forms for the odd ones in the data
    (`G:A-M`, `G:C-`), and borrows the Hebrew words for Aramaic (`A:N-M`)."""
    code = code.strip()
    if not code or code.endswith(':'):
        return ''
    if code in table:
        return table[code]
    if code.startswith('A:'):
        for candidate in (code, code[2:]):
            hebrew = table.get('H:' + candidate)
            if hebrew:
                return hebrew.replace('Hebrew', 'Aramaic', 1)
        generic = {'V': 'Verb', 'N': 'Noun', 'A': 'Adjective', 'Adv': 'Adverb',
                   'Conj': 'Conjunction', 'Prep': 'Preposition', 'Part': 'Particle',
                   'Neg': 'Negative', 'DemP': 'Demonstrative Pronoun',
                   'PerP': 'Personal Pronoun', 'Intj': 'Interjection',
                   'Intg': 'Interrogative'}
        word = generic.get(code[2:].split('-')[0])
        if word:
            return 'Aramaic ' + word
    trimmed = code
    while '-' in trimmed:
        trimmed = trimmed.rsplit('-', 1)[0]
        if trimmed in table:
            return table[trimmed]
    if code.startswith('N:'):
        return 'Hebrew Proper Name'
    return ''


def expand_brief(code, table):
    code = code.strip()
    if not code:
        return ''
    whole = lookup_code(code, table)
    if whole:
        return fix_typos(whole)
    pieces = re.split(r'\s*([/+])\s*', code)
    if len(pieces) > 1:
        words = [w for w in (lookup_code(p, table) for p in pieces[::2]) if w]
        joiner = ' or ' if '/' in pieces[1::2] else ' with '
        return fix_typos(joiner.join(dict.fromkeys(words)))
    return ''


heb_brief, heb_full = code_tables('Morphology codes/TEHMC*')
grk_brief, grk_full = code_tables('Morphology codes/TEGMC*')
# The Aramaic codes (A:V, A:N-M ...) are listed in the Greek file.
heb_brief.update({k: v for k, v in grk_brief.items() if k.startswith('A:')})
print('codes', len(heb_brief), len(heb_full), len(grk_brief), len(grk_full))

# ---- lexicons ---------------------------------------------------------------
for entry in lex.values():
    for stale in ('g', 'm', 'a'):
        entry.pop(stale, None)
seen = set()
for fname, brief, greek in (('Lexicons/TBESH*', heb_brief, False), ('Lexicons/TBESG*', grk_brief, True)):
    for line in read(fname):
        cols = line.split('\t')
        if len(cols) < 8 or not re.match(r'^[HG]\d{4}$', cols[0]):
            continue
        n = int(cols[0][1:])
        key = ('G' if greek else 'H') + str(n)
        if key in seen or key not in lex:
            continue
        seen.add(key)
        entry = lex[key]
        gloss = cols[6].strip()
        if gloss:
            entry['g'] = gloss
        morph = expand_brief(cols[5], brief)
        if morph:
            entry['m'] = morph
        if greek and cols[7].strip():
            entry['a'] = tag_free(cols[7], 2000)
# STEP splits some words into senses (H1984a, H1984b ...). The plain number has
# no row of its own, so combine the distinct sense glosses.
senses = {}
for fname, brief in (('Lexicons/TBESH*', heb_brief), ('Lexicons/TBESG*', grk_brief)):
    for line in read(fname):
        cols = line.split('\t')
        m = re.match(r'^([HG])(\d{4})[a-z]$', cols[0]) if len(cols) >= 8 else None
        if not m:
            continue
        key = m.group(1) + str(int(m.group(2)))
        if key in seen or key not in lex:
            continue
        gloss = cols[6].split(':')[0].strip()
        found = senses.setdefault(key, {'g': [], 'm': expand_brief(cols[5], brief)})
        if gloss and gloss not in found['g']:
            found['g'].append(gloss)
for key, found in senses.items():
    if found['g']:
        lex[key]['g'] = ' / '.join(found['g'][:3])
    if found['m']:
        lex[key]['m'] = found['m']
print('enriched', len(seen), '+ multi-sense', len(senses))

# Strong's origin text sometimes ends ".;" (H477 "contracted for H474.;").
for entry in lex.values():
    if entry.get('d'):
        entry['d'] = entry['d'].replace('.;', '.')
for letter in 'HG':
    write(f'lexicon_{letter.lower()}.json.bz2', {k: v for k, v in lex.items() if k[0] == letter})

# ---- per-verse words --------------------------------------------------------
cantillation = re.compile('[֑-ֽ֯׀׃׆]')


def base_id(tag):
    m = re.match(r'^([HG])0*(\d+)', tag)
    return m.group(1) + m.group(2) if m else None


def verse_key(ref):
    m = re.match(r'^([0-9A-Za-z]{3})\.(\d+)\.(\d+)#', ref)
    return (m.group(1).upper() + '.' + m.group(2) + '.' + m.group(3)) if m else None


def build(files, parser, codes):
    """{book: {'c': {index: expansion}, 'v': {'chapter.verse': 'id|form|translit|code;...'}}}"""
    books = {}
    for path in sorted(src.glob(files)):
        for line in path.read_text(encoding='utf-8-sig').splitlines():
            cols = line.split('\t')
            key = verse_key(cols[0]) if cols else None
            if not key:
                continue
            book, _, cv = key.partition('.')
            entry = books.setdefault(book, {'codes': [], 'index': {}, 'v': {}})
            for sid, form, translit, code in parser(cols):
                if code not in entry['index']:
                    entry['index'][code] = len(entry['codes'])
                    entry['codes'].append(code)
                word = '|'.join([sid, form, translit, str(entry['index'][code])])
                entry['v'][cv] = entry['v'][cv] + ';' + word if cv in entry['v'] else word
    return {
        book: {
            'c': {str(n): expand_full(codes[c]) if c in codes else c for n, c in enumerate(e['codes'])},
            'v': e['v'],
        }
        for book, e in books.items()
    }


def hebrew_words(cols):
    if len(cols) < 6:
        return
    kind = cols[0].split('=')[-1]
    if not (kind.startswith('L') or kind.startswith('Q')):
        return
    tags = re.split(r'[/\\]', cols[4])
    morphs = cols[5].split('/')
    lang = morphs[0][:1] if morphs and morphs[0] else 'H'
    form = cantillation.sub('', cols[1]).replace('/', '').replace('\\', '').rstrip('־')
    translit = cols[2].replace('/', '').replace('\\', '')
    for i, tag in enumerate(tags):
        if '{' not in tag:
            continue
        sid = base_id(tag.strip('{}'))
        if not sid or i >= len(morphs):
            continue
        code = morphs[i] if i == 0 else lang + morphs[i]
        yield sid, form, translit, code


def greek_words(cols):
    if len(cols) < 4:
        return
    kind = cols[0].split('=')[-1]
    if 'K' not in kind:
        return
    m = re.match(r'^(.*?)\s*\((.*)\)\s*$', cols[1])
    form, translit = (m.group(1), m.group(2)) if m else (cols[1], '')
    form = re.sub(r'[¶.,;:!?·\u037e\u0387\u2014]+$', '', form)
    sid, _, code = cols[3].partition('=')
    sid = base_id(sid)
    if sid and code:
        yield sid, form, translit, code


for files, parser, codes in (
    ('Translators Amalgamated OT+NT/TAHOT*.txt', hebrew_words, heb_full),
    ('Translators Amalgamated OT+NT/TAGNT*.txt', greek_words, grk_full),
):
    for book, data in build(files, parser, codes).items():
        write(f'words/{book}.json.bz2', data)

# ---- names ------------------------------------------------------------------
def strip_markup(text):
    """<ref="Exo.6.23">Exo.6.23</ref> -> Exo.6.23, other tags and entities too."""
    text = re.sub(r'<ref=[^>]*>(.*?)</ref>', r'\1', text)
    text = re.sub(r'</?[A-Za-z][^>]*>', '', text)
    return html.unescape(text)


def clean_names(text):
    text = strip_markup(text)
    text = re.sub(r'@[A-Za-z0-9.\-]+(?:\(\?\))?', '', text)
    text = re.sub(r'\([dafe?]\)', '', text)
    return re.sub(r'\s+', ' ', text).replace(' ,', ',').strip(' +,')


names = {}
lines = read('Proper Nouns/TIPNR*')
i = 0
while i < len(lines):
    line = lines[i]
    cols = line.split('\t')
    if line.startswith('$') or not re.match(r'^[^\s–@$‖][^\t]*@[^\t]+=\w+', cols[0]):
        i += 1
        continue
    name = cols[0].split('@')[0].split('|')[-1]
    rec = {'n': name}
    for key, idx in (('d', 1), ('p', 2), ('s', 3), ('w', 4), ('o', 5), ('t', 6)):
        if len(cols) > idx and clean_names(cols[idx]):
            rec[key] = clean_names(cols[idx])
    if len(cols) > 8 and cols[8].strip():
        rec['k'] = cols[8].strip()
    ids = set()
    j = i + 1
    while j < len(lines) and not lines[j].startswith('$'):
        sub = lines[j]
        if sub.startswith('@Brief='):
            rec['b'] = strip_markup(sub[7:]).strip()
        elif sub.startswith('@Short='):
            rec['x'] = strip_markup(sub[7:].split('@Article')[0]).strip()
        elif sub.startswith('–'):
            sc = sub.split('\t')
            if len(sc) > 2 and sc[0].strip('– ').split()[0] in ('Named', 'Spelled', 'Greek', 'Name'):
                for found in re.findall(r'[HG]\d{4}[A-Za-z]?', sc[2]):
                    ids.add(base_id(found))
        j += 1
    if cols[0].count('=') and not ids:
        m = re.search(r'=([HG]\d{4})', cols[0])
        if m:
            ids.add(base_id(m.group(1)))
    # Drop fields that are only a placeholder such as ">" or a map link.
    for field in [f for f, v in rec.items() if f != 'i' and (not re.search(r'\w', v) or 'http' in v)]:
        del rec[field]
    if ids and ('b' in rec or 'd' in rec):
        rec['i'] = sorted(ids)
        names.setdefault(rec['n'] + '|' + ','.join(rec['i']), rec)
    i = j
by_id = {}
records = list(names.values())
for idx, rec in enumerate(records):
    for sid in rec.pop('i'):
        by_id.setdefault(sid, []).append(idx)
write('names.json.bz2', {'r': records, 'i': by_id})
print('study data written:', total, 'bytes compressed')
