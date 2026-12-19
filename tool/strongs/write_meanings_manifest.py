#!/usr/bin/env python3
"""Writes lib/src/features/strongs/data/strongs_meanings_manifest.dart.

Usage: python3 tool/strongs/write_meanings_manifest.py PATH_TO_BIBLE_DATA_CHECKOUT

PATH_TO_BIBLE_DATA_CHECKOUT is a checkout of github.com/Atrion/bible-data.
The size and SHA-256 of strongs/meanings_<lang>.json.gz are read from it, so
the app only ever accepts exactly those files, whatever the branch holds.
"""
import hashlib
import subprocess
import sys
from pathlib import Path

KINDS = {'de': 'translatedGlosses', 'es': 'ubs', 'fr': 'ubs', 'zh': 'ubs'}
OUT = Path(__file__).resolve().parents[2] / (
    'lib/src/features/strongs/data/strongs_meanings_manifest.dart')


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    repo = Path(sys.argv[1])
    entries = []
    for lang, kind in KINDS.items():
        data = (repo / 'strongs' / f'meanings_{lang}.json.gz').read_bytes()
        entries.append(
            f"  '{lang}': StrongsMeaningsFile(\n"
            f"    language: '{lang}',\n"
            f"    kind: StrongsMeaningsKind.{kind},\n"
            f"    size: {len(data)},\n"
            f"    sha256: '{hashlib.sha256(data).hexdigest()}',\n"
            f"  ),\n")
    OUT.write_text(f"""// Written by tool/strongs/write_meanings_manifest.py: do not edit.

import 'package:basic_bible/src/features/strongs/data/strongs_meanings.dart';

/// The repository, branch and folder the meanings files are downloaded
/// from (Atrion/bible-data, public; the files are checked by size and SHA-256,
/// so the branch can move without affecting installed apps).
const String kStrongsMeaningsRepository = 'Atrion/bible-data';
const String kStrongsMeaningsRef = 'main';
const String kStrongsMeaningsFolder = 'strongs';

/// Each language's meanings file, by app language.
const Map<String, StrongsMeaningsFile> kStrongsMeaningsFiles = {{
{''.join(entries)}}};
""", encoding='utf-8')


if __name__ == '__main__':
    main()
