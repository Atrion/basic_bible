import 'dart:io';

import 'package:basic_bible/src/features/annotations/models/user_annotations.dart';
import 'package:basic_bible/src/features/verse_of_day/application/verse_of_day_view_model.dart';
import 'package:basic_bible/src/features/verse_of_day/data/verse_of_day_schedule.dart';
import 'package:basic_bible/src/features/versification/data/versification_table.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where the numbering table is used outside the reader's own verse lookup:
/// notes shown across translations, the Verse of the Day, and passages
/// opened in a Bible that numbers them differently.

final _table = VersificationTable.fromBytes(
  File('assets/versification/tvtms.json.bz2').readAsBytesSync(),
);

BibleReference _ref(String book, int chapter, int? verse) =>
    BibleReference(bookId: book, chapter: chapter, verse: verse);

AnnotationVerseLink _link(
  String book,
  int chapter,
  int verse,
  String translationId,
) => AnnotationVerseLink(
  bookId: book,
  chapter: chapter,
  verse: verse,
  translationId: translationId,
  translationName: translationId,
);

/// What `annotationNumberingProvider` builds for a reader on [reader].
AnnotationNumbering _numbering(String reader) =>
    (link) => _table.convert(
      _ref(link.bookId, link.chapter, link.verse),
      fromTranslation: link.translationId,
      toTranslation: reader,
    );

UserAnnotation _highlight(List<AnnotationVerseLink> verses) => UserAnnotation(
  type: UserAnnotationType.highlight,
  primaryVerse: verses.first,
  linkedVerses: verses.skip(1).toList(),
  highlightColorValue: 0xFFFFEB3B,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  group('recolouring or clearing a highlight made in another translation', () {
    test('Vulgate Psalm 22:1 is cleared when KJV Psalm 23:1 is selected', () {
      final highlight = _highlight([_link('PSA', 22, 1, 'vulg')]);
      final result = removeReferencesFromStandaloneHighlight(highlight, [
        _ref('PSA', 23, 1),
      ], numbering: _numbering('kjv'));
      expect(result, isNull);
    });

    test('only the selected verse of a grouped highlight is taken out', () {
      final highlight = _highlight([
        _link('PSA', 22, 1, 'vulg'),
        _link('PSA', 22, 2, 'vulg'),
      ]);
      final result = removeReferencesFromStandaloneHighlight(highlight, [
        _ref('PSA', 23, 1),
      ], numbering: _numbering('kjv'));
      expect(result, isNotNull);
      expect(result!.allVerses.map((l) => l.verse), [2]);
    });

    test('with notes limited to one translation nothing else is touched', () {
      final highlight = _highlight([_link('PSA', 22, 1, 'vulg')]);
      final result = removeReferencesFromStandaloneHighlight(highlight, [
        _ref('PSA', 22, 1),
      ], translationId: 'kjv');
      expect(result, isNotNull);
      expect(result!.allVerses.map((l) => '${l.translationId}:${l.verse}'), [
        'vulg:1',
      ]);
    });
  });

  group('notes shown across translations', () {
    final hebrewNote = _link('JOL', 3, 1, 'wlc');

    test(
      'a note on Joel 3:1 in a Hebrew Bible sits on Joel 2:28 in the KJV',
      () {
        expect(
          annotationVerseLinkMatchesReference(
            hebrewNote,
            _ref('JOL', 2, 28),
            numbering: _numbering('kjv'),
          ),
          isTrue,
        );
        // ...and not on the verse with the same number.
        expect(
          annotationVerseLinkMatchesReference(
            hebrewNote,
            _ref('JOL', 3, 1),
            numbering: _numbering('kjv'),
          ),
          isFalse,
        );
      },
    );

    test('an English note shown in a Hebrew Bible moves the other way', () {
      final englishNote = _link('JOL', 2, 28, 'kjv');
      expect(
        annotationVerseLinkMatchesReference(
          englishNote,
          _ref('JOL', 3, 1),
          numbering: _numbering('wlc'),
        ),
        isTrue,
      );
    });

    test('two Hebrew-numbered Bibles need no conversion', () {
      expect(
        annotationVerseLinkMatchesReference(
          hebrewNote,
          _ref('JOL', 3, 1),
          numbering: _numbering('hbo'),
        ),
        isTrue,
      );
    });

    test('without a numbering the stored verse is compared as it is', () {
      expect(
        annotationVerseLinkMatchesReference(hebrewNote, _ref('JOL', 3, 1)),
        isTrue,
      );
    });

    test(
      'limited to one translation, only that translation\'s notes match',
      () {
        expect(
          annotationVerseLinkMatchesReference(
            hebrewNote,
            _ref('JOL', 3, 1),
            translationId: 'wlc',
            numbering: _numbering('kjv'),
          ),
          isTrue,
        );
        expect(
          annotationVerseLinkMatchesReference(
            hebrewNote,
            _ref('JOL', 3, 1),
            translationId: 'kjv',
          ),
          isFalse,
        );
      },
    );
  });

  group('Verse of the Day in a Bible numbered differently', () {
    VerseOfDayEntry listed(String reference) =>
        VerseOfDayEntry.parse(reference);

    test('a Hebrew Bible shows Joel 2:28-32 as Joel 3:1-5', () {
      final entry = verseOfDayEntryIn(_table, listed('JOL 2:28-32'), 'wlc');
      expect(
        (entry.bookId, entry.chapter, entry.firstVerse, entry.lastVerse),
        ('JOL', 3, 1, 5),
      );
    });

    test('Psalm 23:1 is Psalm 22:1 in the Septuagint', () {
      final entry = verseOfDayEntryIn(_table, listed('PSA 23:1'), 'lxx');
      expect((entry.chapter, entry.firstVerse, entry.lastVerse), (22, 1, 1));
    });

    test('an English Bible, or a verse that does not differ, is unchanged', () {
      final john = listed('JHN 3:16');
      for (final id in ['kjv', 'web', 'wlc', 'lxx', 'dra']) {
        final entry = verseOfDayEntryIn(_table, john, id);
        expect(
          (entry.bookId, entry.chapter, entry.firstVerse, entry.lastVerse),
          ('JHN', 3, 16, 16),
          reason: id,
        );
      }
    });
  });

  group('a passage opened in another Bible', () {
    test('Joel 2:28-32 (English) is Joel 3:1-5 in a Hebrew Bible', () {
      final range = _table.convertRange(
        BibleReferenceRange(start: _ref('JOL', 2, 28), endVerse: 32),
        fromTranslation: 'kjv',
        toTranslation: 'wlc',
      );
      expect(range.start, _ref('JOL', 3, 1));
      expect(range.endChapter, 3);
      expect(range.endVerse, 5);
    });

    test('a whole chapter moves with its chapter', () {
      final range = _table.convertRange(
        BibleReferenceRange.single(_ref('JOL', 3, null)),
        fromTranslation: 'kjv',
        toTranslation: 'wlc',
      );
      expect(range.start, _ref('JOL', 4, null));
      expect(range.isWholeChapter, isTrue);
      expect(range.endChapter, 4);
    });

    test('a passage that does not differ keeps its numbers', () {
      final range = _table.convertRange(
        BibleReferenceRange(start: _ref('JHN', 3, 16), endVerse: 18),
        fromTranslation: 'kjv',
        toTranslation: 'wlc',
      );
      expect(range.start, _ref('JHN', 3, 16));
      expect(range.endChapter, 3);
      expect(range.endVerse, 18);
    });
  });
}
