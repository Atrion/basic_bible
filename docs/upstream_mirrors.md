# Keeping everything the app needs in our own repositories

From Gravel Hill Bible is built on Basic Bible by PopGTN. So the app, the builds
and the downloads never depend on someone else's repository staying available,
each thing it needs is kept in a repository we control:

| Needed for | Where it lives now | Set up |
|---|---|---|
| Bible downloads (catalog, USFX files, licence notes) | `Atrion/bible-data` (`main`) | done |
| Prebuilt Bible databases (`<id>.sqlite.gz`, 112 files, about 335 MB) | release `sqlite-v6` of `Atrion/bible-data` | run `tools/mirror_sqlite_release.ps1` once (it is in the bible-data files) |
| Strong's meanings in de/es/fr/zh (`strongs/meanings_<lang>.json.gz`) | `Atrion/bible-data` (`main`), listed with size and SHA-256 in `lib/src/features/strongs/data/strongs_meanings_manifest.dart` | copy the `strongs/` folder in, then done |
| Bible parser used by every build (`bible_parser_flutter`, MIT) | fork it to `Atrion/bible_parser_flutter`, then set the repository variable `PARSER_REPO` | see below |
| Hymn books (BHB, NBHB, GHB) | the hymn site catalog, `hymns.fromgravelhill.ca` (fetched by `tool/hymnals/fetch_hymnals.dart`) | already ours |
| Basic Bible app source | `Atrion/basic_bible` | already ours |

The private repository `PopGTN/basic_bible_hymnals` is **not** needed: it is
only for the old route (`make hymnals-private`). Its hymn text is private and
must not be copied into a public repository.

## Using your own copy of the parser

1. On GitHub open https://github.com/PopGTN/bible_parser_flutter and choose
   Fork, owner `Atrion`, keeping the name `bible_parser_flutter` and all
   branches. (The licence is MIT, so a fork is allowed.)
2. In `Atrion/basic_bible`: Settings > Secrets and variables > Actions >
   Variables > New repository variable: name `PARSER_REPO`, value
   `Atrion/bible_parser_flutter`.
3. Run any workflow (for example the test APK). Every workflow reads
   `vars.PARSER_REPO` and falls back to PopGTN's repository only when the
   variable is empty, so nothing in the repo has to change.

The workflows check out the parser's default branch (`main`). A fork does not
update by itself: use "Sync fork" on GitHub when you want his newer changes,
after checking that the app still builds.

## Checking that a mirror is complete

- Bible databases: `tools/mirror_sqlite_release.ps1` compares each file with
  the size and SHA-256 in `catalog/production/bibles.json` before uploading, so
  a file that is damaged or different is never published.
- Strong's meanings: the app refuses any file whose size or SHA-256 differs
  from the manifest, and keeps showing English.
- To check a download address by hand, open it in a browser: the file should
  download (not "Not Found").
