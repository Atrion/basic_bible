#!/usr/bin/env python3
"""Adds STEPBible (Tyndale House, CC BY 4.0) study data to assets/strongs/.

    git clone --depth 1 https://github.com/STEPBible/STEPBible-Data /tmp/step
    python3 tool/strongs/build_step_data.py /tmp/step

Run tool/strongs/build_strongs_lexicon.py first (it writes the base lexicon,
which this script enriches). Outputs, all bzip2-compressed JSON in assets/strongs/:

  lexicon_h / lexicon_g .json.bz2   + g modern gloss, a Abbott-Smith definition
                                    (Greek, public domain), m part of speech
  words/<BOOK>.json.bz2             per-verse words (TAHOT Hebrew OT, TAGNT Greek
                                    NT: every word of every Greek edition, with the
                                    editions that have it, other readings, and the
                                    Hebrew Ketiv), one file per book
  names.json.bz2                    people and places (TIPNR)

Everything is bzip2-compressed JSON, read in the app with the archive package.

Licensing: the Hebrew "brief lexicon" definitions in TBESH are an abridged BDB
supplied by Online Bible, for which STEP says permission is needed, so only the
STEP gloss, form and morphology are taken from it. The Greek definitions are
Abbott-Smith (1922), public domain. TFLSJ (full LSJ) is not used.
"""
import bz2
import unicodedata, html, json, re, sys
from pathlib import Path

src = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/step')
out_dir = Path(__file__).resolve().parents[2] / 'assets/strongs'
lex = {}
for letter in 'hg':
    lex.update(json.loads(bz2.decompress((out_dir / f'lexicon_{letter}.json.bz2').read_bytes())))
# Strong's own range only; STEP's extra numbers are added again below, so a rerun gives the same result.
lex = {k: v for k, v in lex.items() if int(k[1:]) <= (8674 if k[0] == 'H' else 5624)}

total = 0


def write(name, obj):
    global total
    # One Unicode form everywhere (STEP mixes oxia U+1F75 and tonos U+03AE), so the
    # same Greek word is always the same string for search and comparison.
    raw = unicodedata.normalize(
        'NFC', json.dumps(obj, ensure_ascii=False, separators=(',', ':'))
    ).encode()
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
        t = (cut[:end + 1] if end > limit * 0.5 else cut).rstrip() + ' …'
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
    parts = [p for i, p in enumerate(parts) if p not in parts[:i]]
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
def unmatched_close(text):
    """Indexes of ')' with no '(' before them."""
    depth, out = 0, []
    for i, ch in enumerate(text):
        if ch == '(':
            depth += 1
        elif ch == ')':
            if depth:
                depth -= 1
            else:
                out.append(i)
    return out


def close_open(text):
    """Add the ')' Strong's lost where "(…;" was cut at the semicolon, before any trailing mark."""
    text = ''.join(ch for i, ch in enumerate(text) if i not in set(unmatched_close(text)))
    missing = text.count('(') - text.count(')')
    if missing <= 0:
        return text
    tail = re.search(r'[;,.\s]*$', text).group(0)
    return text[: len(text) - len(tail)] + ')' * missing + tail.strip()


def balance_entry(entry):
    d, x = entry.get('d') or '', entry.get('x') or ''
    # A "(" in the derivation closed by a ")" in the meaning: the split fell inside the brackets.
    if d.count('(') > d.count(')') and unmatched_close(x):
        i = unmatched_close(x)[-1]
        entry['x'] = (x[:i] + x[i + 1:]).strip()
        entry['d'] = close_open(d)
    for field in ('d', 'x', 'k'):
        if entry.get(field):
            entry[field] = close_open(entry[field])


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
        gloss = cols[6].split(':')[0].strip()  # STEP writes 'mighty: ox'; keep the headword
        if gloss:
            entry['g'] = gloss
        morph = expand_brief(cols[5], brief)
        if morph:
            entry['m'] = morph
        if greek and cols[7].strip():
            entry['a'] = tag_free(cols[7], 2000)
# STEP attaches the wrong Abbott-Smith article to a few forms (ὑμᾶς, σέ and σοί show the article for αὐτός,
# μόδιος the one for μοιχαλίς); a missing article is better than another word's.
for bad in ('G3426', 'G4571', 'G4671', 'G4675', 'G4776', 'G5209', 'G5210', 'G5213'):
    if bad in lex:
        lex[bad].pop('a', None)
if 'G5209' in lex and not lex['G5209'].get('m') and lex.get('G5210', {}).get('m'):
    lex['G5209']['m'] = lex['G5210']['m']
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
# ---- text clean-up ----------------------------------------------------------
KIND_FIXES = (
    ('Greek Noun Neuter', 'Greek Noun (Neuter)'),
    (' with no gender', ''),
    ('Proper Name of a Male some kind', 'Proper Name (Masculine)'),
    ('Proper Name of a Female of some kind OR of a Location', 'Proper Name'),
    ('Proper Name of a Female of some kind', 'Proper Name (Feminine)'),
    ('Proper Name (Masculine) of some kind', 'Proper Name (Masculine)'),
    ('Proper Name of some kind', 'Proper Name'),
    ('Proper Name (Masculine) of a Person', 'Proper Name of a Male Person'),
    ('Proper Name (Feminine) of a Person', 'Proper Name of a Female Person'),
    ('Proper Name (Masculine) of a Location', 'Proper Name of a Location'),
    ('Proper Name (Feminine) of a Location', 'Proper Name of a Location'),
    (' (ie not the name of a person or place)', ''),
    (' (upper case for other than a person or place)', ''),
)


def clean_kind(kind):
    for old, new in KIND_FIXES:
        kind = kind.replace(old, new)
    if len(kind) > 80:  # one STEP code chains a dozen word types together
        kind = kind.split(' WITH ')[0] + ' (compound form)'
    return kind


def clean_text(text):
    """Tidy punctuation left behind where tags or Hebrew words were removed."""
    text = re.sub(r'\{(?![HG]\d)([^{}]*)\}', r'\1', text)  # {father} -> father (keeps {H123} links)
    # STEP's editorial notes ("lemma אי missing vowel, corrected to אִי", "xlit x corrected to y").
    text = re.sub(r'\s*\b(?:lemma|xlit)\b[^;{}]*?corrected to[^;{}]*', '', text)
    text = re.sub(r'\b(or|and)(\s+(or|and))+\b', r'\1', text)
    for _ in range(3):
        text = re.sub(r'\b(or|and)\s*;', r'\1', text)
        text = re.sub(r'([;,])\s*;', r'\1', text)
    text = re.sub(r'\s+([;,.:)])', r'\1', text)
    text = re.sub(r'\(\s+', '(', text)
    text = re.sub(r'([,;])\((?!\))', r'\1 (', text)
    text = re.sub(r'\.;', '.', text)
    text = re.sub(r'[,;]\)', ')', text)
    text = re.sub(r'\s*\(\)', '', text)
    text = re.sub(r'\s*\b(?:Also|Compare|See(?: also)?)\s*\.\s*$', '', text)  # its link was lost
    return re.sub(r'  +', ' ', text).strip()


for entry in lex.values():
    for field in ('d', 'x', 'k'):
        if entry.get(field):
            entry[field] = clean_text(entry[field])
    for field in ('d', 'x', 'k'):
        if entry.get(field):
            # A link to a number the dictionary lacks (Strong's own typo) becomes plain text.
            entry[field] = re.sub(
                r'\{([HG])0*(\d+)\}',
                lambda m: m.group(0) if m.group(1) + m.group(2) in lex else m.group(1) + m.group(2),
                entry[field],
            )
            entry[field] = re.sub(r'\s*\[\s*$', '', entry[field])
    balance_entry(entry)
    if entry.get('m'):
        entry['m'] = clean_kind(entry['m'])
    if entry.get('a'):
        entry['a'] = entry['a'].replace('??', '')

# STEP numbers beyond Strong's own: Hebrew prefixes and suffixes (H9001-H9039: "them", "me", "and"),
# Abbott-Smith words Strong's lacks (G6000s) and a few LSJ words (G7000-G9999). They appear in the
# words files, so give them dictionary entries too.
step_used = set()
for path in src.glob('Translators Amalgamated OT+NT/TA*.txt'):
    for found in re.findall(r'\b([HG](?:[6-9]\d{3}|[1-9]\d{4}))[A-Za-z]?\b', path.read_text(encoding='utf-8-sig')):
        step_used.add(found)
extras = 0
for fname, brief, greek in (('Lexicons/TBESH*', heb_brief, False), ('Lexicons/TBESG*', grk_brief, True)):
    for line in read(fname):
        cols = line.split('\t')
        if len(cols) < 8 or not re.match(r'^[HG]\d{4,5}$', cols[0]):
            continue
        key = ('G' if greek else 'H') + str(int(cols[0][1:]))
        if key in lex or key not in step_used:
            continue
        if re.search(r'a (?:Form|Spelling|Name) of', cols[1]) and cols[2][:1] == key[0]:
            continue  # a spelling of another number: the words are tagged with that one (ALIASES below)
        entry = {'w': cols[3].strip(), 't': cols[4].strip()}
        gloss = cols[6].split(':')[0].strip()
        if re.fullmatch(r'\[[^\w?]*\]', gloss):
            continue  # STEP's own marks for punctuation, not words
        if gloss:
            entry['g'] = gloss
        morph = expand_brief(cols[5], brief)
        if morph:
            entry['m'] = morph
        text = tag_free(cols[7], 2000)
        if text:
            entry['a' if greek else 'x'] = text
        if not entry.get('m'):  # STEP gives no kind for its affixes and a few LSJ words
            low = text.lower()
            if greek:
                entry['m'] = 'Greek Word'
            elif low.startswith('prefix') or 'prefix' in low.split(':')[0]:
                entry['m'] = 'Hebrew Prefix'
            elif 'suffix' in low:
                entry['m'] = 'Hebrew Suffix'
            else:
                entry['m'] = 'Hebrew Affix'
        lex[key] = entry
        extras += 1
print('extra STEP entries', extras)

for letter in 'HG':
    write(f'lexicon_{letter.lower()}.json.bz2', {k: v for k, v in lex.items() if k[0] == letter})

# ---- per-verse words --------------------------------------------------------
cantillation = re.compile('[֑-ֽ֯׀׃׆]')


def base_id(tag):
    m = re.match(r'^([HG])0*(\d+)', tag)
    return m.group(1) + m.group(2) if m else None


def verse_key(ref):
    """KJV 'BOOK.chapter.verse'. Hebrew refs are 'Psa.22.1(22.2)' (KJV first); Greek refs
    are 'Php.1.16[1.17]' (KJV in the brackets) and may carry a '{...}' variant."""
    m = re.match(r'^([0-9A-Za-z]{3})\.(\d+)\.(\d+)(?:\([^)]*\))?(?:\[(\d+)\.(\d+)\])?(?:\{[^}]*\})?#', ref)
    if not m:
        return None
    chapter, verse = (m.group(4), m.group(5)) if m.group(4) else (m.group(2), m.group(3))
    return m.group(1).upper() + '.' + chapter + '.' + verse


# STEP gives some forms their own number (G6063 oida, "a Form of G1492"). Tag the word with
# the dictionary number a reader will open, so "In this verse" finds it.
ALIASES = {}
for fname in ('Lexicons/TBESG*', 'Lexicons/TBESH*'):
    for line in read(fname):
        cols = line.split('\t')
        if len(cols) > 2 and re.match(r'^[HG]\d{4}$', cols[0]) and re.search(r'a (?:Form|Spelling|Name) of', cols[1]):
            target = base_id(cols[2]) if re.match(r'^[HG]\d{4}', cols[2]) else None
            if target and target[0] == cols[0][0] and target != base_id(cols[0]) and target in lex and base_id(cols[0]) not in lex:
                ALIASES[base_id(cols[0])] = target
print('aliases', len(ALIASES), ALIASES)


def expand_code(code, codes):
    """A morphology code in words. Joined forms ('CONJ + G1565=D-NPM') list each part."""
    if code in codes:
        text = expand_full(codes[code])
    else:
        pieces = []
        for piece in re.split(r'\s*\+\s*', code):
            piece = piece.split('=', 1)[1] if '=' in piece else piece
            pieces.append(expand_full(codes[piece]) if piece in codes else piece)
        text = ' + '.join(pieces)
    return text.replace('Conjunction+Imperfect', 'Consecutive Imperfect')


def clean_variant(text):
    """One variant reading as short plain text. STEP writes a meaning variant as
    'form (t=translit) gloss - G0300=CODE in: TR+Byz' and a spelling variant as
    'Tyn+WH: Δαυεὶδ ; +TR: Δαβὶδ ;'. Both become 'form (translit) gloss [in TR+Byz]' style
    pieces with no field separators."""
    text = text.strip()
    if not text:
        return ''
    m = re.match(r'^(\S+)\s*\(t=([^)]*)\)\s*(.*?)\s*-\s*[GH]\d+\S*(?:\s+in:\s*(.*))?$', text)
    if m:
        form, translit, gloss, eds = m.groups()
        text = f"{form} ({translit}) {gloss}".strip() + (f" [{eds.strip()}]" if eds else '')
    else:
        parts = [re.sub(r'^\+', '', p.strip()) for p in text.split(';')]
        text = ' · '.join(p for p in parts if p)
    text = re.sub(r'[|;\t]+', ' ', text)
    return re.sub(r'\s+', ' ', text).strip()


def clean_gloss(text):
    """The word's meaning in this verse, as STEP words it: no field or word separators, and
    STEP's own markers ([implied], <not translated>) kept for the reader."""
    text = re.sub(r'\{[\d.]+\}', ' ', text)  # {22}: where the word sits in another edition's order
    text = re.sub(r'[|;\t]+', ' ', text.replace('/', ' ').replace('\\', ' '))
    return re.sub(r'\s+', ' ', text).strip().rstrip(',.;:·').strip()


GREEK_EDITIONS = ('NA28', 'NA27', 'Tyn', 'SBL', 'WH', 'Treg', 'TR', 'Byz')


def build(files, parser, codes):
    """{book: {'c': {index: expansion}, 'v': {'chapter.verse': 'id|form|translit|code|gloss|editions|variants;...'}}}
    The gloss, editions and variants are optional trailing fields; editions is '' when every
    edition has the word (Greek) or the text is the plain Leningrad reading (Hebrew). variants
    is how other editions (Greek) or the written Ketiv (Hebrew) read this word, in plain text."""
    books = {}
    for path in sorted(src.glob(files)):
        for line in path.read_text(encoding='utf-8-sig').splitlines():
            cols = line.split('\t')
            key = verse_key(cols[0]) if cols else None
            if not key:
                continue
            book, _, cv = key.partition('.')
            entry = books.setdefault(book, {'codes': [], 'index': {}, 'v': {}})
            for sid, form, translit, code, gloss, editions, variants in parser(cols):
                sid = ALIASES.get(sid, sid)
                if code not in entry['index']:
                    entry['index'][code] = len(entry['codes'])
                    entry['codes'].append(code)
                word = '|'.join([sid, form, translit, str(entry['index'][code]), clean_gloss(gloss), editions, variants])
                word = word.rstrip('|')
                entry['v'][cv] = entry['v'][cv] + ';' + word if cv in entry['v'] else word
    return {
        book: {
            'c': {str(n): expand_code(c, codes) for n, c in enumerate(e['codes'])},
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
    glosses = cols[3].split('/') if len(cols) > 3 else []
    aligned = len(glosses) == len(tags)
    editions = 'Q' if kind.startswith('Q') else ''  # the Qere: a scribal correction (Ketiv noted in STEP)
    # The Ketiv ('K= pronunciation (consonants) "meaning" (parsing)') is what is written; the
    # Qere is what is read. STEP gives it in the meaning-variants column.
    ketiv = ''
    if editions and len(cols) > 6:
        m = re.match(r'^K=\s*(\S+)\s+\(([^)]*)\)\s+"([^"]*)"', cols[6].strip())
        if m:
            translit_k, written, meaning = m.groups()
            ketiv = clean_variant(
                f"{cantillation.sub('', written).replace('/', '').replace(chr(92), '').replace('׃', '')} ({translit_k.replace('/', '')}) {meaning.replace('/ ', ' ').replace('/', '')}"
            )
    for i, tag in enumerate(tags):
        if '{' not in tag:
            continue
        sid = base_id(tag.strip('{}'))
        if not sid or i >= len(morphs):
            continue
        code = morphs[i] if i == 0 else lang + morphs[i]
        gloss = glosses[i] if aligned else (cols[3] if len(cols) > 3 and sum('{' in t for t in tags) == 1 else '')
        yield sid, form, translit, code, gloss, editions, (ketiv if i == 0 else '')


def greek_words(cols):
    if len(cols) < 4:
        return
    # Every word is kept, including the ones the Textus Receptus (the KJV's text) lacks: their
    # editions list leaves 'TR' out, which is how the sheet shows they are not in the KJV's Greek.
    m = re.match(r'^(.*?)\s*\((.*)\)\s*$', cols[1])
    form, translit = (m.group(1), m.group(2)) if m else (cols[1], '')
    form = re.sub(r'^[\[(]+', '', form)  # [[Καὶ ... ]] mark passages some manuscripts omit
    form = re.sub(r'[¶.,;:!?·\]\)¬\u037e\u0387\u2014]+$', '', form)
    # A contracted word is two words in one: "G2532=CONJ + G1565=D-NSM" (kakeinos).
    gloss = cols[2] if len(cols) > 2 else ''
    present = [e for e in (cols[5].split('+') if len(cols) > 5 else []) if e in GREEK_EDITIONS]
    editions = '' if len(present) == len(GREEK_EDITIONS) or not present else '+'.join(present)
    variants = ' · '.join(
        v for v in (clean_variant(cols[6]) if len(cols) > 6 else '', clean_variant(cols[7]) if len(cols) > 7 else '') if v
    )
    for piece in re.split(r'\s*\+\s*', cols[3]):
        sid, _, code = piece.partition('=')
        sid = base_id(sid.strip())
        if sid and code:
            yield sid, form, translit, code.strip(), gloss, editions, variants
            gloss = ''  # a contracted word's meaning belongs to its first part
            variants = ''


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
    text = re.sub(r'\s*\(Multiple references, see article for details\)', '', text)
    return html.unescape(text)


def tidy_names(text):
    """TIPNR identifiers -> plain words: Bethel_1, daughter2_of_Lot, Unnamed#1, Name=H0804H."""
    text = re.sub(r'\s*\([^()=]*=[HG]\d{4}[A-Za-z]?\)', '', text)       # (Jerusalem=H3389)
    text = re.sub(r'=[HG]\d{4}[A-Za-z]?', '', text)                        # Asshur=H0804H
    text = re.sub(r'^([^=]{1,60})=\s*(\w)', lambda m: m.group(2).upper(), text)  # "Abronah= near X"
    text = re.sub(r'Unnamed#\d+', 'unnamed', text)
    text = re.sub(r'_\d+\b', '', text)
    text = text.replace('_', ' ')
    text = re.sub(r'\b([a-z]+)\d\b', r'\1', text)
    return re.sub(r'\s+', ' ', text).strip()


def clean_names(text):
    text = strip_markup(text)
    text = re.sub(r'@[A-Za-z0-9.\-]+(?:\(\?\))?', '', text)
    text = re.sub(r'\([dafe?]\)', '', text)
    return tidy_names(re.sub(r'\s+', ' ', text).replace(' ,', ',').strip(' +,>'))


def parse_refs(text):
    """TIPNR's abbreviated reference list ("1Sa.26.7-9; 2Sa.2.18,24; 3.30; 10.10") as
    'BOOK.chapter.verse' keys. "ff" and other open-ended marks count as their first verse."""
    keys, book, chapter = set(), None, None
    for token in re.split(r'\s*;\s*', text):
        token = re.sub(r'ff|\?', '', token).strip()
        m = re.match(r'^([1-3]?[A-Za-z]{2,3})\.(.*)$', token)
        if m:
            book, token = m.group(1).upper(), m.group(2)
        if not book or not re.match(r'^\d+\.\d', token):
            continue
        chapter, _, verses = token.partition('.')
        for part in verses.split(','):
            part = part.strip()
            span = re.match(r'^(\d+)-(\d+)$', part)
            if span and int(span.group(2)) - int(span.group(1)) < 200:
                keys.update(f'{book}.{chapter}.{v}' for v in range(int(span.group(1)), int(span.group(2)) + 1))
            elif re.match(r'^\d+', part):
                keys.add(f'{book}.{chapter}.{re.match(r"^\d+", part).group(0)}')
    return keys


names = {}
lines = read('Proper Nouns/TIPNR*')
i = 0
while i < len(lines):
    line = lines[i]
    cols = line.split('\t')
    if line.startswith('$') or not re.match(r'^[^\s–@$‖][^\t]*@[^\t]+=\w+', cols[0]):
        i += 1
        continue
    name = tidy_names(cols[0].split('@')[0].split('|')[-1])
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
            rec['b'] = tidy_names(strip_markup(sub[7:]))
        elif sub.startswith('@Short='):
            rec['x'] = tidy_names(strip_markup(sub[7:].split('@Article')[0]))
        elif sub.startswith('– Total'):
            sc = sub.split('\t')
            if len(sc) > 4:
                rec.setdefault('_refs', set()).update(parse_refs(sc[4]))
        elif sub.startswith('–'):
            sc = sub.split('\t')
            if sub.startswith('– Named') and len(sc) > 4:  # every verse, where "Total" gives runs ("3.4ff")
                rec.setdefault('_refs', set()).update(parse_refs(sc[4]))
            if len(sc) > 2 and sc[0].strip('– ').split()[0] in ('Named', 'Spelled', 'Greek', 'Name'):
                for found in re.findall(r'[HG]\d{4}[A-Za-z]?', sc[2]):
                    ids.add(base_id(found))
        j += 1
    if cols[0].count('=') and not ids:
        m = re.search(r'=([HG]\d{4})', cols[0])
        if m:
            ids.add(base_id(m.group(1)))
    if rec.get('d', '').lower() == rec['n'].lower():
        del rec['d']
    # Drop fields that are only a placeholder such as ">" or a map link.
    for field in [f for f, v in rec.items() if f not in ('i', '_refs') and (not re.search(r'\w', v) or 'http' in v)]:
        del rec[field]
    if ids and ('b' in rec or 'd' in rec):
        rec['i'] = sorted(ids)
        names.setdefault(cols[0], rec)
    i = j
by_id = {}
records = list(names.values())


def letters(text):
    return re.sub(r'[^a-z]', '', text.lower())


# STEP links one Strong's number to every record that mentions it (the LORD, H3068, also
# lists Jerusalem). Keep the records whose name appears in the dictionary entry's own gloss,
# KJV renderings or definition; when none do, keep them all.
def entry_text(sid):
    e = lex.get(sid)
    return letters(' '.join(str(e.get(f) or '') for f in ('g', 'k', 'x', 'd'))) if e else ''


def relevant(sid, idxs):
    text = entry_text(sid)
    if not text or len(idxs) < 2:
        return idxs
    keep = [i for i in idxs if letters(records[i]['n'].split('_')[0])[:4] in text]
    return keep or idxs

for idx, rec in enumerate(records):
    for sid in rec.pop('i'):
        by_id.setdefault(sid, []).append(idx)
by_id = {sid: relevant(sid, idxs) for sid, idxs in by_id.items()}
used = {i for idxs in by_id.values() for i in idxs}
remap = {old: new for new, old in enumerate(sorted(used))}
records = [records[i] for i in sorted(used)]
by_id = {sid: [remap[i] for i in idxs] for sid, idxs in by_id.items()}
# Where one number names several people, keep each one's verses so the sheet can pick the
# person from the verse it was opened in. Everything else drops its list.
ambiguous = {i for idxs in by_id.values() if len(idxs) > 1 for i in idxs}
for idx, rec in enumerate(records):
    refs = sorted(rec.pop('_refs', ()))
    if idx in ambiguous and refs:
        rec['v'] = refs
write('names.json.bz2', {'r': records, 'i': by_id})
print('study data written:', total, 'bytes compressed')
