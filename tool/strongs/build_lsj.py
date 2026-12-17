#!/usr/bin/env python3
"""Builds the full LSJ lexicon bundled with the app from STEP Bible's TFLSJ files.

    python3 tool/strongs/build_lsj.py /tmp/step [assets/strongs]

Writes assets/strongs/lsj.json.bz2 (about 4 MB). The app reads it only when a
reader opens the "Full LSJ entry" on a Greek Strong's sheet.

The data is Tyndale House's formatted LSJ (CC BY 4.0, STEPBible.org).

Entry markup (plain text, compact):
  \\n<level>   starts a paragraph; level 0-4 is its indent
  \\x01 \\x02    bold on / off
  \\x0b \\x0c    italic on / off
  \\x03 label \\x05 detail \\x04   a citation: `label` is shown, `detail` (authors,
                works, dates) opens when tapped
"""
import bz2
import glob
import hashlib
import html
import json
import re
import sys
from pathlib import Path
import unicodedata

src = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/step')
out = Path(sys.argv[2] if len(sys.argv) > 2 else 'assets/strongs')
VERSION = 1

CTRL = re.compile(r'[\x00-\x08\x0b-\x1f]')


def cite(match):
    detail = html.unescape(match.group(1)).strip()
    label = html.unescape(re.sub(r'<[^>]+>', '', match.group(2))).strip()
    detail, label = CTRL.sub('', detail), CTRL.sub('', label)
    return '\x03' + label + ('\x05' + detail if detail else '') + '\x04'


def convert(raw):
    text = raw
    anchor = r'<a [^>]*?title="([^"]*)"[^>]*>(.*?)</a>'
    text = re.sub(r'\[' + anchor + r'\]', cite, text, flags=re.S)
    text = re.sub(anchor, cite, text, flags=re.S)
    text = re.sub(r'<b>', '\x01', text)
    text = re.sub(r'</b>', '\x02', text)
    text = re.sub(r'<i>', '\x0b', text)
    text = re.sub(r'</i>', '\x0c', text)
    paragraphs, level, current = [], 0, []

    def flush():
        body = ''.join(current).strip()
        if body:
            paragraphs.append(f'{level}{body}')
        current.clear()

    for piece in re.split(r'(<Level\d>|<br\s*/?>|<BR\s*/?>)', text):
        m = re.match(r'<Level(\d)>', piece)
        if m:
            flush()
            level = int(m.group(1))
        elif re.match(r'<br', piece, re.I):
            flush()
        else:
            piece = re.sub(r'<[^>]+>', '', piece)  # </Level>, <u>, <ref>, <date> ...
            current.append(html.unescape(piece))
    flush()
    body = '\n'.join(paragraphs)
    body = re.sub(r'\{([^{}]{1,40})\}', r'\1', body)  # {ἀγαπάζω} cross-references
    body = body.replace('__', '')
    body = re.sub(r'[ \t\u00a0]+', ' ', body)
    body = re.sub(r' *\n *', '\n', body)
    return unicodedata.normalize('NFC', body)


entries = {}
for path in sorted(glob.glob(str(src / 'Lexicons' / 'TFLSJ*'))):
    for line in open(path, encoding='utf-8-sig'):
        cols = line.rstrip('\n').split('\t')
        if len(cols) < 8 or not re.match(r'^G\d{4,5}$', cols[0]):
            continue
        key = 'G' + str(int(cols[0][1:]))
        body = convert(cols[7])
        if not body:
            continue
        if key in entries and body not in entries[key]:
            entries[key] += '\n0' + body
        else:
            entries.setdefault(key, body)

out.mkdir(parents=True, exist_ok=True)
data = json.dumps({'v': VERSION, 'e': entries}, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
packed = bz2.compress(data, 9)
(out / 'lsj.json.bz2').write_bytes(packed)
print(f'{len(entries)} entries, {len(packed)} bytes, sha256 {hashlib.sha256(packed).hexdigest()[:12]}')
