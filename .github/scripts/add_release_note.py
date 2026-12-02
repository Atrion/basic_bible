#!/usr/bin/env python3
"""Add (or refresh) a short note about a desktop build in a GitHub Release's
description, so the release page explains the extra files.

usage: add_release_note.py TAG KEY "Title" "FILE NAME" "How to use it"

Each platform owns one block between HTML comments, so running a build again
replaces its own block and never touches the rest of the notes.
"""
import re
import subprocess
import sys

tag, key, title, file_name, how = sys.argv[1:6]
start, end = f"<!-- fgh-{key}-start -->", f"<!-- fgh-{key}-end -->"

body = subprocess.run(
    ["gh", "release", "view", tag, "--json", "body", "--jq", ".body"],
    check=True, capture_output=True, text=True,
).stdout.rstrip("\n")

block = f"{start}\n**{title}:** `{file_name}`. {how}\n{end}"
pattern = re.compile(re.escape(start) + r".*?" + re.escape(end), re.S)
if pattern.search(body):
    body = pattern.sub(lambda _: block, body)
else:
    heading = "### Also in this release"
    body = body + ("\n" if heading in body else f"\n\n{heading}\n")
    body += block

subprocess.run(["gh", "release", "edit", tag, "--notes", body], check=True)
print(f"Release notes for {tag} now mention {file_name}")
