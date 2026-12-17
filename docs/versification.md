# Verse numbering across Bibles (versification)

Not every Bible numbers its verses the same way. English Bibles (the KJV, the
bundled one, and nearly every English translation) agree; Hebrew, Latin
(Vulgate / Douay) and Greek (Septuagint) Bibles differ in places: Psalm titles,
Psalms 9-147 in the Latin and Greek, Genesis 32, Joel, Malachi, Job 41, Daniel 4,
and a lot of the Apocrypha. Without a mapping, Joel 2:28 in the KJV would open
the wrong verse in a Hebrew Bible.

The app keeps one small table, `assets/versification/tvtms.json.bz2` (about 12 KB),
built from STEP Bible's TVTMS (Tyndale House, CC BY 4.0). It lists, for the
Hebrew (`H`), Latin (`L`), Greek (`G`) and Greek-with-unnumbered-Psalm-titles (`T`)
traditions, the verse ranges that differ from English, and says which tradition
each downloadable Bible follows, book by book.

Code: `lib/src/features/versification/` (`VersificationTable`,
`versificationTableProvider`). Where it is used is listed in `CONTEXT.md`
("Verse numbering across traditions").

## Rebuilding the table

Do this when a Bible is added to, removed from or changed in the `bible-data`
repository (its verse structure decides which tradition it follows), or when STEP
Bible publishes a new TVTMS.

1. Get current clones (nothing needs to be pushed from them):
   - `https://github.com/STEPBible/STEPBible-Data` (reads `Versification/TVTMS*.txt`)
   - `https://github.com/Atrion/bible-data` (reads `catalog/production/bibles.json`
     and `bibles/**/*_usfx.zip`). It must contain the `kjva` Bible: the KJV with
     the Apocrypha is the English reference the books are checked against.
2. From the repo root:

   ```
   python3 tool/versification/build_versification.py <STEPBible-Data> <bible-data>
   ```

   (or `make versification STEP=<STEPBible-Data> BIBLE_DATA=<bible-data>`). It takes
   about 30 seconds, prints how many rows each tradition has and which numbering
   every Bible follows, and writes `assets/versification/tvtms.json.bz2`.
3. Check the result:

   ```
   python3 tool/versification/check_versification.py <bible-data>
   flutter test test/features/versification/
   ```

   The check converts every verse of every Bible that has its own numbering to
   English and compares it with the KJV with Apocrypha. It prints, per Bible and
   book, verses that land on a verse English does not have ("missing") and English
   verses nothing reaches ("unreached"), and exits 1 when a book has more than a
   few missing verses in chapters English has. "Unreached" is normal where a Bible
   simply lacks verses English prints (the Greek Sirach, the Vulgate Judith).
4. Commit the regenerated `assets/versification/tvtms.json.bz2` (and any test
   that needed updating).

## What the build does

- Reads the condensed TVTMS rows for the English, Hebrew, Latin and Greek columns
  and keeps only the rows where the numbering differs from English. Where TVTMS lists
  alternatives for the same verses in one section, the first one is kept; a Greek
  column variant that adds a long passage (Malachi 4:1-35) is skipped.
- Derives the `T` column (Brenton-style Greek Psalms, title unnumbered) from the
  Greek one: same chapters, verse numbers one lower in the Psalms whose title the Greek
  numbering counts as verse 1. TVTMS itself lists only a few Psalms for it.
- Gives each Bible a default tradition from its own verse counts (Psalms 3, 4 and 9,
  Genesis 32, the chapter counts of Joel and Malachi).
- Then checks every book of every Bible against the KJV with Apocrypha and uses the
  tradition that fits that book clearly better than the default. That is how a
  Bible that follows English numbering except for one book is described: Dutch
  OpenVertaling has Vulgate-numbered Job 41 and Tobit, the Geneva Bible has
  Hebrew-numbered Daniel 4, Brenton's Jeremiah and Baruch are the Greek ones.
- Points verses a Bible has past the end of the English chapter (the Vulgate's longer
  Tobit and Sirach chapters) at the last English verse, so a converted reference
  never names a verse that does not exist.

## What was checked (Apocrypha included)

Every Bible in `bible-data` that has its own numbering was converted verse by verse
and compared with the KJV with Apocrypha: the Douay-Rheims and the Clementine
Vulgate (Latin), the LXX, the Brenton and Updated Brenton Septuagints, the LXX2012
editions, the Dutch OpenVertaling Bibles, the Croatian Šarić Bible and the Hebrew and
Masoretic texts. Bibles that follow English numbering throughout (the KJVA, RV and
WEB family and others) were used as the control. After the changes above, in the
chapters English also has, nothing lands on a verse English does not have, apart
from three verses of the Greek Esther and three Psalm verses in one Ukrainian
edition. Round trips (to English and back) stay in the same chapter for the Latin
and Hebrew Bibles; the Greek has a handful of verses in the Tabernacle chapters of
Exodus (36-39) and Jeremiah 30 and 34 that come back one chapter off, where the
Greek order differs.

## Known limits

- Where a tradition splits or joins verses (one verse becomes two), the nearest
  verse is chosen, never a verse in a different chapter.
- Books English has no counterpart for keep their own numbers: the Greek Esther with
  its additions (`ESG`), the Greek Daniel with Susanna and Bel (`DAG`), 3 and 4
  Maccabees, Psalm 151 as a separate book, and Brenton's Ezra (which holds Ezra and
  Nehemiah as one book).
- The Latin Judith and Esther additions are a different text from the Greek, so some
  English verses have no Latin match.
- Dutch OpenVertaling's Judith, Sirach and Maccabees (and a few other Bibles' Apocrypha)
  follow neither the English nor the Vulgate numbering exactly; they are left as English,
  so a passage there can be a few verses off.
- Prayer verses are saved without a translation, so they are not converted.
- Search results, the Strong's concordance and cross-references come from the Bible
  being read and need no conversion.

## Tests

- `test/features/versification/versification_test.dart`: which Bible follows which
  numbering, Hebrew/Latin/Greek to English and back, Psalms, the Apocrypha,
  the per-book classification, Job 41 in a Vulgate-numbered Job.
- `test/features/versification/versification_usage_test.dart`: notes across
  translations, the Verse of the Day, passages opened in another Bible.
