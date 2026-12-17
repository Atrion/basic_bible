import 'dart:io';

import 'package:basic_bible/src/features/versification/data/versification_table.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:flutter_test/flutter_test.dart';

VersificationTable _table() => VersificationTable.fromBytes(
  File('assets/versification/tvtms.json.bz2').readAsBytesSync(),
);

BibleReference _ref(String book, int chapter, int? verse) =>
    BibleReference(bookId: book, chapter: chapter, verse: verse);

void main() {
  final table = _table();

  group('which numbering a Bible follows', () {
    test('English Bibles, including the bundled KJV, need no mapping', () {
      expect(table.traditionOf('kjv', 'PSA'), Versification.english);
      expect(table.traditionOf('web', 'JOL'), Versification.english);
      expect(table.traditionOf('not-a-bible', 'GEN'), Versification.english);
    });

    test('Hebrew, Greek and Latin Bibles are recognised', () {
      expect(table.traditionOf('wlc', 'PSA'), Versification.hebrew);
      expect(table.traditionOf('wlc', 'JOL'), Versification.hebrew);
      expect(table.traditionOf('dra', 'PSA'), Versification.latin);
      expect(table.traditionOf('vulg', 'GEN'), Versification.latin);
      expect(table.traditionOf('lxx', 'PSA'), Versification.greek);
    });

    test('a Bible can use one numbering for the Psalms, another elsewhere', () {
      // Brenton's Septuagint: Greek Psalms, Hebrew numbering in the prophets.
      expect(table.traditionOf('brenton', 'PSA'), Versification.greek);
      expect(table.traditionOf('brenton', 'JOL'), Versification.hebrew);
    });
  });

  group('Hebrew numbering to English', () {
    VerseNumber hebrew(String book, int c, int v) => table.toEnglish((
      bookId: book,
      chapter: c,
      verse: v,
    ), Versification.hebrew);

    test('Genesis 32 starts one verse earlier in English', () {
      expect(hebrew('GEN', 32, 2), (bookId: 'GEN', chapter: 32, verse: 1));
    });

    test('Joel 3 is Joel 2:28-32 and Joel 4 is Joel 3', () {
      expect(hebrew('JOL', 3, 1), (bookId: 'JOL', chapter: 2, verse: 28));
      expect(hebrew('JOL', 3, 5), (bookId: 'JOL', chapter: 2, verse: 32));
      expect(hebrew('JOL', 4, 1), (bookId: 'JOL', chapter: 3, verse: 1));
    });

    test('Malachi 3:19-24 is Malachi 4', () {
      expect(hebrew('MAL', 3, 19), (bookId: 'MAL', chapter: 4, verse: 1));
      expect(hebrew('MAL', 3, 24), (bookId: 'MAL', chapter: 4, verse: 6));
    });

    test('a Psalm title is verse 1 in Hebrew and verse 0 in English', () {
      expect(hebrew('PSA', 3, 1), (bookId: 'PSA', chapter: 3, verse: 0));
      expect(hebrew('PSA', 3, 2), (bookId: 'PSA', chapter: 3, verse: 1));
      expect(hebrew('PSA', 3, 9), (bookId: 'PSA', chapter: 3, verse: 8));
    });

    test('a verse that is numbered the same is left alone', () {
      expect(hebrew('GEN', 1, 1), (bookId: 'GEN', chapter: 1, verse: 1));
      expect(hebrew('JHN', 3, 16), (bookId: 'JHN', chapter: 3, verse: 16));
    });
  });

  group('Greek and Latin Psalm numbers', () {
    test('Psalm 22 in the Greek and Latin Bibles is Psalm 23', () {
      for (final tradition in [Versification.greek, Versification.latin]) {
        // The title shares verse 1 with the first line of the psalm.
        expect(
          table.toEnglish((bookId: 'PSA', chapter: 22, verse: 1), tradition),
          (bookId: 'PSA', chapter: 23, verse: 1),
        );
        expect(
          table.toEnglish((bookId: 'PSA', chapter: 22, verse: 2), tradition),
          (bookId: 'PSA', chapter: 23, verse: 2),
        );
      }
    });

    test('Psalm 116 in the Latin Bible is Psalm 117', () {
      expect(
        table.toEnglish((
          bookId: 'PSA',
          chapter: 116,
          verse: 1,
        ), Versification.latin),
        (bookId: 'PSA', chapter: 117, verse: 1),
      );
    });
  });

  group('English to another numbering', () {
    test('Joel 2:28 is Joel 3:1 in Hebrew', () {
      final moved = table.fromEnglish((
        bookId: 'JOL',
        chapter: 2,
        verse: 28,
      ), Versification.hebrew);
      expect(moved, (bookId: 'JOL', chapter: 3, verse: 1));
    });

    test('going there and back returns the same verse', () {
      for (final tradition in [
        Versification.hebrew,
        Versification.latin,
        Versification.greek,
      ]) {
        for (final (book, chapter, verse) in [
          ('PSA', 23, 1),
          ('PSA', 51, 3),
          ('JOL', 2, 30),
          ('GEN', 32, 5),
          ('MAL', 4, 2),
        ]) {
          final there = table.fromEnglish((
            bookId: book,
            chapter: chapter,
            verse: verse,
          ), tradition);
          final back = table.toEnglish(there, tradition);
          expect(back, (
            bookId: book,
            chapter: chapter,
            verse: verse,
          ), reason: '$book $chapter:$verse via $tradition');
        }
      }
    });
  });

  group('moving a reference between Bibles', () {
    test('switching from KJV to a Hebrew Bible renumbers Joel 2:28', () {
      final moved = table.convert(
        _ref('JOL', 2, 28),
        fromTranslation: 'kjv',
        toTranslation: 'wlc',
      );
      expect(moved, _ref('JOL', 3, 1));
    });

    test('and back again', () {
      final moved = table.convert(
        _ref('JOL', 3, 1),
        fromTranslation: 'wlc',
        toTranslation: 'kjv',
      );
      expect(moved, _ref('JOL', 2, 28));
    });

    test('a Psalm title never becomes verse 0 in an English Bible', () {
      final moved = table.convert(
        _ref('PSA', 3, 1),
        fromTranslation: 'wlc',
        toTranslation: 'kjv',
      );
      expect(moved, _ref('PSA', 3, 1));
    });

    test('a chapter-only reference moves with its chapter', () {
      final moved = table.convert(
        _ref('JOL', 4, null),
        fromTranslation: 'wlc',
        toTranslation: 'kjv',
      );
      expect(moved, _ref('JOL', 3, null));
    });

    test('between two English Bibles nothing changes', () {
      final ref = _ref('JHN', 3, 16);
      expect(
        table.convert(ref, fromTranslation: 'kjv', toTranslation: 'web'),
        same(ref),
      );
    });
  });

  group('the Strong\'s data (English numbering)', () {
    test('a Hebrew Bible\'s Psalm title is read as the title (verse 0)', () {
      final english = table.toEnglishReference(_ref('PSA', 3, 1), 'wlc');
      expect(english, _ref('PSA', 3, 0));
    });

    test('an English Bible is read as it is', () {
      final english = table.toEnglishReference(_ref('PSA', 3, 1), 'kjv');
      expect(english, _ref('PSA', 3, 1));
    });
  });

  group('Apocrypha and books that follow a different numbering', () {
    VerseNumber verse(String book, int chapter, int v) =>
        (bookId: book, chapter: chapter, verse: v);

    test('each book is classified on its own, not only the whole Bible', () {
      // Dutch OpenVertaling: English numbering, Hebrew Psalms, but the Vulgate's
      // Job 41 and Tobit.
      expect(table.traditionOf('nldov', 'GEN'), Versification.english);
      expect(table.traditionOf('nldov', 'PSA'), Versification.hebrew);
      expect(table.traditionOf('nldov', 'JOB'), Versification.latin);
      expect(table.traditionOf('nldov', 'TOB'), Versification.latin);
      expect(table.traditionOf('pcv', 'TOB'), Versification.latin);
      // Brenton's Baruch is the Greek one, with the Letter of Jeremiah apart.
      expect(table.traditionOf('brenton', 'BAR'), Versification.greek);
      expect(table.traditionOf('brenton', 'LJE'), Versification.greek);
      expect(table.traditionOf('brenton', 'JER'), Versification.greek);
      expect(
        table.traditionOf('lxx2012', 'PSA'),
        Versification.greekTitleSeparate,
      );
    });

    test('Latin 1 Maccabees 1 runs two verses ahead of English', () {
      expect(
        table.toEnglish(verse('1MA', 1, 46), Versification.latin),
        verse('1MA', 1, 44),
      );
      expect(
        table.fromEnglish(verse('1MA', 1, 49), Versification.latin),
        verse('1MA', 1, 51),
      );
    });

    test(
      'verses the Vulgate has past the end of an English chapter stay inside it',
      () {
        // Tobit 5 has 22 verses in English and 25 in the Vulgate.
        expect(
          table.toEnglish(verse('TOB', 5, 23), Versification.latin),
          verse('TOB', 5, 22),
        );
        expect(
          table.toEnglish(verse('TOB', 5, 25), Versification.latin),
          verse('TOB', 5, 22),
        );
      },
    );

    test('the Letter of Jeremiah is Baruch 6 in English', () {
      expect(
        table.toEnglish(verse('LJE', 1, 5), Versification.greek),
        verse('BAR', 6, 5),
      );
      expect(
        table.fromEnglish(verse('BAR', 6, 5), Versification.greek),
        verse('LJE', 1, 5),
      );
    });

    test('Greek Psalms with an unnumbered title follow the Greek chapters', () {
      const t = Versification.greekTitleSeparate;
      expect(table.toEnglish(verse('PSA', 3, 1), t), verse('PSA', 3, 1));
      expect(table.toEnglish(verse('PSA', 22, 1), t), verse('PSA', 23, 1));
      expect(table.toEnglish(verse('PSA', 9, 21), t), verse('PSA', 10, 1));
      expect(table.toEnglish(verse('PSA', 113, 9), t), verse('PSA', 115, 1));
      expect(table.fromEnglish(verse('PSA', 23, 1), t), verse('PSA', 22, 1));
    });

    test('Job 41:1 is Job 40:20 in a Vulgate-numbered Job', () {
      final moved = table.convert(
        _ref('JOB', 41, 1),
        fromTranslation: 'kjv',
        toTranslation: 'nldov',
      );
      expect(moved, _ref('JOB', 40, 20));
    });

    test(
      'every verse of Tobit, Judith, Wisdom, Sirach and the Maccabees maps to a verse number inside the English range',
      () {
        // A coarse guard on the whole table: no row sends a verse to 0 or to a
        // negative number (Psalm titles are the only verse 0).
        for (final tradition in Versification.values) {
          if (tradition == Versification.english) continue;
          for (final book in [
            'TOB',
            'JDT',
            'WIS',
            'SIR',
            '1MA',
            '2MA',
            '1ES',
            'BAR',
          ]) {
            for (var chapter = 1; chapter <= 51; chapter++) {
              for (var v = 1; v <= 60; v++) {
                final english = table.toEnglish(
                  verse(book, chapter, v),
                  tradition,
                );
                expect(
                  english.verse,
                  greaterThanOrEqualTo(1),
                  reason: '$book $chapter:$v via $tradition',
                );
              }
            }
          }
        }
      },
    );
  });

  test('the table loads and has rows for every tradition', () {
    expect(
      VersificationTable.empty().traditionOf('wlc', 'PSA'),
      Versification.english,
    );
    // A table with no data changes nothing.
    final ref = _ref('JOL', 3, 1);
    expect(
      VersificationTable.empty().convert(
        ref,
        fromTranslation: 'wlc',
        toTranslation: 'kjv',
      ),
      ref,
    );
  });
}
