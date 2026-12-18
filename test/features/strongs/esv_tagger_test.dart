import 'dart:io';

import 'package:basic_bible/src/features/strongs/data/esv_tagger.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:flutter_test/flutter_test.dart';

// The ESV's words are Crossway's and are not in this repository; these verses
// are short quotations written out only to check the position counting.
final _tags = EsvTags.fromBytes(
  File('assets/strongs/esv_tags.json.bz2').readAsBytesSync(),
);

BibleVerse _verse(String text, [List<BibleVerseSpan> spans = const []]) =>
    BibleVerse(number: 1, text: text, spans: spans);

Map<String, String> _tagged(List<BibleVerseSpan> spans) => {
  for (final span in spans)
    if (StrongsId.fromSpan(span).isNotEmpty)
      span.text.trim(): StrongsId.fromSpan(span).map((id) => id.key).join(' '),
};

void main() {
  group('looksLikeEsv', () {
    test('by id or by name', () {
      expect(looksLikeEsv(id: 'esv', name: 'x'), isTrue);
      expect(looksLikeEsv(id: 'esv2016', name: 'x'), isTrue);
      expect(looksLikeEsv(id: 'x', name: 'English Standard Version'), isTrue);
      expect(looksLikeEsv(id: 'x', name: 'My ESV (2016)'), isTrue);
      expect(looksLikeEsv(id: 'kjv', name: 'King James Version'), isFalse);
      expect(looksLikeEsv(id: 'resv', name: 'Reserved'), isFalse);
    });
  });

  group('EsvTags', () {
    test('covers every book of the Protestant canon', () {
      expect(_tags.positionsOf('GEN', 1, 1), isNotNull);
      expect(_tags.positionsOf('SNG', 1, 1), isNotNull);
      expect(_tags.positionsOf('EZK', 1, 1), isNotNull);
      expect(_tags.positionsOf('JHN', 3, 16), isNotNull);
      expect(_tags.positionsOf('REV', 22, 21), isNotNull);
    });

    test('Genesis 1:1 positions are the ones STEP lists', () {
      final positions = _tags.positionsOf('GEN', 1, 1)!;
      expect(positions[3], ['H7225']);
      expect(positions[4], ['H430']);
      expect(positions[5], ['H1254']);
      expect(positions[7], ['H8064']);
      expect(positions[10], ['H776']);
    });

    test('two words can share one number, and a word can have two', () {
      final gen2 = _tags.positionsOf('GEN', 1, 2)!;
      expect(gen2[4], ['H8414']);
      expect(gen2[5], ['H8414']); // "without form"
      final gen4 = _tags.positionsOf('GEN', 1, 4)!;
      expect(gen4[6], ['H216', 'H3588']);
    });
  });

  group('tagVerseSpans', () {
    const text = 'In the beginning, God created the heavens and the earth.';

    test('puts the numbers on the words, whatever the punctuation', () {
      final spans = tagVerseSpans(
        _verse(text),
        _tags.positionsOf('GEN', 1, 1)!,
      )!;
      expect(spans.map((s) => s.text).join(), text);
      expect(_tagged(spans), {
        'beginning,': 'H7225',
        'God': 'H430',
        'created': 'H1254',
        'heavens': 'H8064',
        'earth.': 'H776',
      });
    });

    test('keeps the formatting of the spans it cuts', () {
      final original = [
        BibleVerseSpan(
          text: 'In the beginning, ',
          kind: BibleVerseSpanKind.normal,
          metadata: {},
        ),
        BibleVerseSpan(
          text: 'God created',
          kind: BibleVerseSpanKind.emphasis,
          metadata: {'footnoteMarkers': 'a'},
        ),
        BibleVerseSpan(
          text: ' the heavens and the earth.',
          kind: BibleVerseSpanKind.normal,
          metadata: {},
        ),
      ];
      final spans = tagVerseSpans(
        _verse(text, original),
        _tags.positionsOf('GEN', 1, 1)!,
      )!;
      expect(spans.map((s) => s.text).join(), text);
      final god = spans.firstWhere((s) => s.text.trim() == 'God');
      expect(god.kind, BibleVerseSpanKind.emphasis);
      // The footnote marker stays once, after the last piece of its span.
      expect(
        spans.where((s) => s.metadata.containsKey('footnoteMarkers')),
        hasLength(1),
      );
      expect(
        spans.lastWhere((s) => s.text.trim() == 'created').metadata,
        containsPair('footnoteMarkers', 'a'),
      );
    });

    test('leaves a verse alone when it has too few words or is tagged', () {
      final positions = _tags.positionsOf('GEN', 1, 1)!;
      expect(tagVerseSpans(_verse('In the beginning'), positions), isNull);
      final already = _verse(text, [
        BibleVerseSpan(
          text: text,
          kind: BibleVerseSpanKind.word,
          metadata: {'strongs': 'H430'},
        ),
      ]);
      expect(tagVerseSpans(already, positions), isNull);
    });
  });

  test('tagEsvBooks tags a whole book and leaves other verses', () {
    const books = [
      BibleBook(
        id: 'GEN',
        name: 'Genesis',
        shortName: 'Gen',
        bookNumber: 1,
        chapters: [
          BibleChapter(
            number: 1,
            verses: [
              BibleVerse(
                number: 1,
                text:
                    'In the beginning, God created the heavens and the earth.',
              ),
              BibleVerse(number: 99, text: 'No tags for this verse.'),
            ],
          ),
        ],
      ),
    ];
    final tagged = tagEsvBooks(books, _tags);
    final verses = tagged.single.chapters.single.verses;
    expect(verses[0].spans, isNotEmpty);
    expect(verses[1].spans, isEmpty);
  });

  group('numbers printed as digits', () {
    // The tag file does not count "130" as a word; it keys it by its value.
    const gen53 =
        'When Adam had lived 130 years, he fathered a son in his own '
        'likeness, after his image, and named him Seth.';

    test('numeralsOf lists them by value', () {
      expect(_tags.numeralsOf('GEN', 5, 3)['130'], ['H3967', 'H7970']);
      expect(_tags.positionsOf('GEN', 5, 3)!.containsKey(130), isFalse);
      expect(_tags.numeralsOf('GEN', 1, 1), isEmpty);
    });

    test(
      'a number with a comma is keyed by its first group and last digits',
      () {
        expect(_tags.numeralsOf('NUM', 1, 21).keys, contains('46+00'));
        expect(_tags.numeralsOf('EXO', 38, 26).keys, contains('603+50'));
        final spans = tagVerseSpans(
          _verse('the number of those listed was 46,500.'),
          {
            for (var i = 1; i < 3; i++) i: ['H1'],
          },
          numerals: _tags.numeralsOf('NUM', 1, 21),
        )!;
        expect(_tagged(spans)['46,500.'], isNotNull);
      },
    );

    test('the number is skipped when counting and tagged by its value', () {
      final spans = tagVerseSpans(
        _verse(gen53),
        _tags.positionsOf('GEN', 5, 3)!,
        numerals: _tags.numeralsOf('GEN', 5, 3),
      )!;
      final tagged = _tagged(spans);
      expect(tagged['lived'], 'H2421');
      expect(tagged['130'], 'H3967 H7970');
      expect(tagged['years,'], 'H8141');
      expect(tagged['fathered'], 'H3205');
      expect(tagged['likeness,'], 'H1823');
      expect(tagged['image,'], 'H6754');
    });
  });
}
