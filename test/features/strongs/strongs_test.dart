import 'dart:io';

import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/features/strongs/application/lsj_providers.dart';
import 'package:basic_bible/src/features/strongs/application/strongs_providers.dart';
import 'package:basic_bible/src/features/strongs/data/strongs_lexicon.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:basic_bible/src/features/strongs/presentation/strongs_sheet.dart';
import 'package:basic_bible/src/features/strongs/presentation/strongs_tap.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:basic_bible/src/services/shared_preferences_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

StrongsLexicon _bundled({required bool hebrew}) => StrongsLexicon.fromBytes(
  File(
    'assets/strongs/lexicon_${hebrew ? 'h' : 'g'}.json.bz2',
  ).readAsBytesSync(),
);

StrongsBookWords _bundledBook(String id) => StrongsBookWords.fromJson(
  decodeStrongsBytesSync(
    File('assets/strongs/words/$id.json.bz2').readAsBytesSync(),
  ),
);

StrongsNames _bundledNames() => StrongsNames.fromJson(
  decodeStrongsBytesSync(
    File('assets/strongs/names.json.bz2').readAsBytesSync(),
  ),
);

BibleVerseSpan _word(String text, String? strongs, {String key = 'strongs'}) =>
    BibleVerseSpan(
      text: text,
      kind: strongs == null
          ? BibleVerseSpanKind.normal
          : BibleVerseSpanKind.word,
      metadata: {if (strongs != null) key: strongs},
    );

void main() {
  pendingTapTests();
  group('StrongsId.tryParse', () {
    test('reads the forms Bible data and people use', () {
      for (final text in [
        'H430',
        'h430',
        'H0430',
        ' H 430 ',
        'strong:H430',
        "Strong's H430",
      ]) {
        expect(
          StrongsId.tryParse(text),
          const StrongsId(true, 430),
          reason: text,
        );
      }
      expect(StrongsId.tryParse('G25'), const StrongsId(false, 25));
      expect(StrongsId.tryParse('G0025'), const StrongsId(false, 25));
      expect(StrongsId.tryParse('G25a'), const StrongsId(false, 25));
    });

    test('rejects words, zero and numbers past the dictionary', () {
      for (final text in [
        '',
        'love',
        'H',
        'H0',
        'H100000',
        'G100000',
        'X12',
        'H12 G3',
      ]) {
        expect(StrongsId.tryParse(text), isNull, reason: text);
      }
      expect(StrongsId.tryParse('H8674'), isNotNull);
      expect(StrongsId.tryParse('G5624'), isNotNull);
      // STEP's extra numbers above Strong's own.
      expect(StrongsId.tryParse('H9038'), isNotNull);
      expect(StrongsId.tryParse('G6006'), isNotNull);
      expect(StrongsId.tryParse('G20447'), isNotNull);
    });

    test('key is unpadded and padded is four digits', () {
      const id = StrongsId(true, 430);
      expect(id.key, 'H430');
      expect(id.padded, 'H0430');
      expect(const StrongsId(false, 25).padded, 'G0025');
    });

    test('a span can carry several numbers, under either metadata key', () {
      expect(StrongsId.fromSpan(_word('God', 'H0430 H1')), const [
        StrongsId(true, 430),
        StrongsId(true, 1),
      ]);
      expect(StrongsId.fromSpan(_word('love', 'G0025', key: 'strong')), const [
        StrongsId(false, 25),
      ]);
      expect(StrongsId.fromSpan(_word('the', null)), isEmpty);
    });
  });

  group('bundled dictionary', () {
    final hebrew = _bundled(hebrew: true);
    final greek = _bundled(hebrew: false);

    test('has every Hebrew and Greek entry', () {
      for (var n = 1; n <= 8674; n++) {
        expect(hebrew.lookup(StrongsId(true, n)), isNotNull, reason: 'H$n');
      }
      var greekCount = 0;
      for (var n = 1; n <= 5624; n++) {
        if (greek.lookup(StrongsId(false, n)) != null) greekCount++;
      }
      // Strong's numbering leaves gaps (2717, 3203-3302).
      expect(greekCount, 5523);
    });

    test('H430 is Elohim', () {
      final entry = hebrew.lookup(const StrongsId(true, 430))!;
      expect(entry.word, isNotEmpty);
      expect(entry.transliteration, contains('lôhîym'));
      expect(entry.origin, contains('{H433}'));
      expect(entry.kjvUsage, contains('God'));
      expect(entry.gloss, 'God');
      expect(entry.partOfSpeech, contains('Noun'));
    });

    test('G25 is agapao', () {
      final entry = greek.lookup(const StrongsId(false, 25))!;
      // Not compared as a literal: the data and a typed string can differ in
      // Unicode normalisation (precomposed vs combining accents).
      expect(entry.word, isNotEmpty);
      expect(entry.transliteration, startsWith('agap'));
      expect(entry.definition, contains('to love'));
      expect(entry.kjvUsage, contains('love'));
      expect(entry.gloss, 'to love');
      expect(entry.partOfSpeech, 'Greek Verb');
      expect(entry.fullDefinition, isNotEmpty);
    });

    test('there is no entry for a number Strong left unused', () {
      expect(greek.lookup(const StrongsId(false, 3250)), isNull);
    });
  });

  group('STEP Bible data', () {
    test('Genesis 1:1 lists its words in order, with parsing', () {
      final words = _bundledBook('GEN').wordsOf(1, 1);
      expect(words.first.id, const StrongsId(true, 7225));
      expect(words.first.parsing, contains('Noun'));
      expect(words.any((w) => w.id == const StrongsId(true, 430)), isTrue);
      expect(words.every((w) => w.form.isNotEmpty), isTrue);
    });

    test('John 3:16 has the verb for love', () {
      final words = _bundledBook('JHN').wordsOf(3, 16);
      final love = words.where((w) => w.id == const StrongsId(false, 25));
      expect(love, isNotEmpty);
      expect(love.first.parsing, contains('Verb'));
    });

    test('words carry their meaning in this verse', () {
      final love = _bundledBook(
        'JHN',
      ).wordsOf(3, 16).firstWhere((w) => w.id == const StrongsId(false, 25));
      expect(love.gloss, 'loved');
      final created = _bundledBook(
        'GEN',
      ).wordsOf(1, 1).firstWhere((w) => w.id == const StrongsId(true, 1254));
      expect(created.gloss, 'he created');
    });

    test('Greek words say which editions have them', () {
      final words = _bundledBook('JHN').wordsOf(3, 16);
      final theGod = words.firstWhere(
        (w) => w.id == const StrongsId(false, 2316),
      );
      expect(theGod.editions, isEmpty); // every edition has it
      final him = words.firstWhere((w) => w.id == const StrongsId(false, 846));
      expect(him.editions, containsAll(['TR', 'Byz']));
      expect(him.editions, isNot(contains('NA28')));
    });

    test('a verse that is not in the book has no words', () {
      expect(_bundledBook('GEN').wordsOf(1, 999), isEmpty);
    });

    test('names know who H175 is', () {
      final found = _bundledNames().lookup(const StrongsId(true, 175));
      expect(found, isNotEmpty);
      expect(found.first.name, contains('Aaron'));
    });

    test('several people under one number are narrowed and listed', () {
      final names = _bundledNames();
      final judas = names.lookup(const StrongsId(false, 2455));
      expect(judas.length, greaterThan(3));
      final kept = relevantStrongsNames(
        judas,
        'Proper Name (Masculine) of a Person',
      );
      expect(kept.every((n) => n.kind == 'Male'), isTrue);
      // A place number with no place record keeps what STEP links to it.
      final judah = names.lookup(const StrongsId(false, 2448));
      expect(relevantStrongsNames(judah, 'Proper Name of a Location'), judah);
      const place = StrongsName(name: 'Judea', kind: 'Place');
      const man = StrongsName(name: 'Judah', kind: 'Male');
      expect(
        relevantStrongsNames(const [man, place], 'Proper Name of a Location'),
        [place],
      );
    });

    test(
      'God is not a proper name, so the sheet will not show names for H430',
      () {
        final entry = _bundled(
          hebrew: true,
        ).lookup(const StrongsId(true, 430))!;
        expect(entry.partOfSpeech, isNot(contains('Proper Name')));
        final aaron = _bundled(
          hebrew: true,
        ).lookup(const StrongsId(true, 175))!;
        expect(aaron.partOfSpeech, contains('Proper Name'));
      },
    );

    test('the LORD (H3068) is not listed with Jerusalem', () {
      final found = _bundledNames().lookup(const StrongsId(true, 3068));
      expect(found.map((n) => n.name), ['LORD']);
    });

    test('names read as plain words, with no STEP identifiers', () {
      final judas = _bundledNames().lookup(const StrongsId(false, 2455));
      final text = judas
          .expand(
            (n) => [n.name, n.description, n.brief, n.summary, n.children],
          )
          .whereType<String>()
          .join(' ');
      expect(text, isNot(matches(RegExp(r'[_#@]|=[HG]\d'))));
      expect(text, isNot(contains('see article')));
    });

    test('verses whose numbering differs from the Hebrew still have words', () {
      // Psalm 22 counts its title as verse 1 in Hebrew; Psalm 22:12 is Bashan.
      final psalm = _bundledBook('PSA');
      final ids = psalm.wordsOf(22, 12).map((w) => w.id.key);
      expect(ids, contains('H1316'));
      expect(psalm.wordsOf(22, 19).map((w) => w.id.key), contains('H3068'));
      // Philippians 1:16 and 1:17 are swapped in the Greek text.
      expect(_bundledBook('PHP').wordsOf(1, 17), isNotEmpty);
      expect(_bundledBook('2CO').wordsOf(13, 14), isNotEmpty);
    });

    test('a word has the number STEP gave it and the one the KJV used', () {
      // The KJV tags "departed" H3212 where STEP tags the headword H1980.
      final ids = _bundledBook('GEN').wordsOf(12, 4).map((w) => w.id.key);
      expect(ids, containsAll(['H1980', 'H3212']));
      // Romans 8:28 "we know": STEP's own form number G6063 is G1492 here.
      final rom = _bundledBook('ROM').wordsOf(8, 28).map((w) => w.id.key);
      expect(rom, contains('G1492'));
      expect(rom, isNot(contains('G6063')));
    });

    test('the verse picks the person when one number names several', () {
      final judas = _bundledNames().lookup(const StrongsId(false, 2455));
      const kind = 'Proper Name (Masculine) of a Person';
      final betrayer = relevantStrongsNames(judas, kind, verse: 'LUK.22.3');
      expect(betrayer, hasLength(1));
      expect(betrayer.single.brief, contains('betrayed'));
      final galilean = relevantStrongsNames(judas, kind, verse: 'ACT.5.37');
      expect(galilean.single.brief, contains('Galilean'));
      // A verse no record lists keeps every candidate.
      expect(
        relevantStrongsNames(judas, kind, verse: 'MAT.1.2').length,
        greaterThan(3),
      );
    });

    test('every person under a number is kept, so John can be told apart', () {
      final john = _bundledNames().lookup(const StrongsId(false, 2491));
      expect(john.length, greaterThanOrEqualTo(4));
      const kind = 'Proper Name (Masculine) of a Person';
      final baptist = relevantStrongsNames(john, kind, verse: 'MAT.3.1');
      expect(baptist.single.brief, contains('Baptist'));
      final apostle = relevantStrongsNames(john, kind, verse: 'MAT.4.21');
      expect(apostle.single.brief, contains('Zebedee'));
    });

    test("STEP's extra numbers have dictionary entries", () {
      final amphi = _bundled(
        hebrew: false,
      ).lookup(const StrongsId(false, 6006));
      expect(amphi, isNotNull);
      expect(amphi!.word, 'ἀμφιβάλλω');
      final them = _bundled(hebrew: true).lookup(const StrongsId(true, 9038))!;
      expect(them.gloss, 'them');
      // Every word of every book has an entry (or is a numbered spelling that
      // points at one).
      final hebrewLexicon = _bundled(hebrew: true);
      final greekLexicon = _bundled(hebrew: false);
      for (final book in ['EXO', 'MRK']) {
        final words = _bundledBook(book);
        final chapters = book == 'EXO' ? 40 : 16;
        for (var c = 1; c <= chapters; c++) {
          for (var v = 1; v <= 60; v++) {
            for (final word in words.wordsOf(c, v)) {
              final lexicon = word.id.isHebrew ? hebrewLexicon : greekLexicon;
              expect(
                lexicon.lookup(word.id),
                isNotNull,
                reason: '$book $c:$v ${word.id}',
              );
            }
          }
        }
      }
    });

    test('Greek words the Textus Receptus lacks are kept, without TR', () {
      // John 1:16 "ὅτι" is in the modern editions but not in the KJV's Greek.
      final that = _bundledBook('JHN')
          .wordsOf(1, 16)
          .firstWhere((w) => w.id.key == 'G3754' && w.form == 'ὅτι');
      expect(that.editions, isNotEmpty);
      expect(that.editions, isNot(contains('TR')));
      expect(that.editions, contains('NA28'));
    });

    test('Greek words carry how other editions read them', () {
      final david = _bundledBook(
        'MAT',
      ).wordsOf(1, 1).firstWhere((w) => w.id.key == 'G1138');
      expect(david.variants, contains('Δαβὶδ'));
      expect(david.variants, isNot(contains('|')));
      expect(david.variants, isNot(contains(';')));
      // Luke 23:40: the other editions read ἐπιτιμῶν where the KJV has ἐπετίμα.
      final rebuking = _bundledBook(
        'LUK',
      ).wordsOf(23, 40).where((w) => w.variants.contains('ἐπετίμα'));
      expect(rebuking, isNotEmpty);
    });

    test('a Hebrew Qere carries the Ketiv, the form that is written', () {
      final golan = _bundledBook(
        'JOS',
      ).wordsOf(20, 8).firstWhere((w) => w.id.key == 'H1474');
      expect(golan.isQere, isTrue);
      expect(golan.variants, contains('גָּלוֹן'));
    });

    test('a verse missing from STEP gets the KJV numbers, unparsed', () {
      // Joshua 21:36 is not in the Leningrad text STEP follows.
      final words = _bundledBook('JOS').wordsOf(21, 36);
      expect(words.map((w) => w.id.key), contains('H1221'));
      expect(words.every((w) => w.parsing.isEmpty), isTrue);
    });

    test('every number the KJV tags in a verse has a word listed for it', () {
      // Matthew 1:22 "spoken": STEP numbers ῥηθέν G2046, the KJV G4483.
      final ids = _bundledBook('MAT').wordsOf(1, 22).map((w) => w.id.key);
      expect(ids, containsAll(['G2046', 'G4483']));
    });

    test('STEP-only Greek words are listed under the KJV number', () {
      // Mark 1:16 "casting": the KJV tags βάλλω G906, STEP has ἀμφιβάλλω.
      final words = _bundledBook('MRK').wordsOf(1, 16);
      expect(
        words.where((w) => w.id.key == 'G906').map((w) => w.form),
        contains('ἀμφιβάλλοντας'),
      );
      final you = _bundled(hebrew: false).lookup(const StrongsId(false, 5209))!;
      expect(you.partOfSpeech, contains('Pronoun'));
    });

    test('Textus Receptus words and contracted words are kept', () {
      // "David the king begat" (Matthew 1:6): "the king" is in the TR only.
      final king = _bundledBook(
        'MAT',
      ).wordsOf(1, 6).where((w) => w.id.key == 'G935');
      expect(king, hasLength(2));
      // κἀκεῖ is "and" + "there" in one word, so both numbers find it.
      final ids = _bundledBook('MAT').wordsOf(5, 23).map((w) => w.id.key);
      expect(ids, containsAll(['G2532', 'G1563']));
    });

    test('dictionary text has no editorial notes or unbalanced brackets', () {
      for (final hebrew in [true, false]) {
        final lexicon = _bundled(hebrew: hebrew);
        final max = hebrew ? 8674 : 5624;
        for (var n = 1; n <= max; n++) {
          final entry = lexicon.lookup(StrongsId(hebrew, n));
          if (entry == null) continue;
          for (final text in [entry.origin, entry.definition]) {
            if (text == null) continue;
            expect(text, isNot(contains('corrected to')), reason: entry.id.key);
            expect(
              '('.allMatches(text).length,
              equals(')'.allMatches(text).length),
              reason: '${entry.id.key}: $text',
            );
          }
        }
      }
    });

    test('brackets around disputed passages are not part of the word', () {
      final words = _bundledBook('MRK').wordsOf(16, 20);
      expect(words.last.form, 'ἀμήν');
    });

    test('words with several senses still have a gloss and kind of word', () {
      final halal = _bundled(hebrew: true).lookup(const StrongsId(true, 1984))!;
      expect(halal.gloss, contains('/'));
      expect(halal.partOfSpeech, 'Hebrew Verb');
      for (var n = 1; n <= 8674; n++) {
        final entry = _bundled(hebrew: true).lookup(StrongsId(true, n))!;
        expect(entry.gloss, isNotNull, reason: 'H$n has no gloss');
      }
    });

    test('definitions carry no braces and no raw morphology codes', () {
      final father = _bundled(hebrew: true).lookup(const StrongsId(true, 2))!;
      expect(father.definition, 'father');
      final elisha = _bundled(hebrew: true).lookup(const StrongsId(true, 477))!;
      expect(elisha.origin, isNot(contains('.;')));
      final greek = _bundled(hebrew: false);
      for (var n = 1; n <= 5624; n++) {
        final kind = greek.lookup(StrongsId(false, n))?.partOfSpeech ?? '';
        expect(kind, isNot(endsWith(' Neuter')), reason: 'G$n: $kind');
        expect(kind, isNot(contains('some kind')), reason: 'G$n: $kind');
      }
      final joined = _bundledBook('MAT');
      for (var v = 1; v <= 25; v++) {
        for (final word in joined.wordsOf(1, v)) {
          expect(
            word.parsing,
            isNot(matches(RegExp(r'[A-Z]-[A-Z0-9]|=|G\d{4}'))),
          );
        }
      }
    });
  });

  group('concordance helpers', () {
    final verse = BibleVerse(
      number: 1,
      text: 'In the beginning God created',
      spans: [
        _word('In the', null),
        _word('beginning', 'H7225'),
        _word('God', 'H0430'),
        _word('created', 'H1254'),
      ],
    );

    test('StrongsWord lists the tagged words in order', () {
      final words = StrongsWord.fromVerse(verse);
      expect(words.map((w) => w.text), ['beginning', 'God', 'created']);
      expect(words[1].ids, const [StrongsId(true, 430)]);
    });

    test('searchStrongsInMemory finds a number written either way', () {
      final books = [
        BibleBook(
          id: 'GEN',
          name: 'Genesis',
          shortName: 'Gen',
          bookNumber: 1,
          chapters: [
            BibleChapter(number: 1, verses: [verse]),
            BibleChapter(
              number: 2,
              verses: [
                BibleVerse(
                  number: 4,
                  text: 'LORD God',
                  spans: [_word('LORD God', 'H430')],
                ),
                BibleVerse(
                  number: 5,
                  text: 'none',
                  spans: [_word('none', 'H4300')],
                ),
              ],
            ),
          ],
        ),
      ];
      final hits = searchStrongsInMemory(books, const StrongsId(true, 430));
      expect(hits.map((h) => '${h.hit.chapter}:${h.hit.verse}'), [
        '1:1',
        '2:4',
      ]);
      expect(hits.first.words, ['God']);
      expect(
        searchStrongsInMemory(books, const StrongsId(true, 430), limit: 1),
        hasLength(1),
      );
    });
  });

  testWidgets('the sheet shows the entry and links its cross-references', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          strongsLexiconProvider.overrideWith(
            (ref, hebrew) async => _bundled(hebrew: hebrew),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showStrongsSheet(context, const StrongsId(true, 430)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text("Strong's H430"), findsOneWidget);
    expect(find.text('Find all verses'), findsOneWidget);
    // The origin, "plural of H433", links to the other entry.
    expect(find.text('H433'), findsOneWidget);
    await tester.tap(find.text('H433'));
    await tester.pumpAndSettle();
    expect(find.text("Strong's H433"), findsOneWidget);
  });

  testWidgets('a Greek sheet opens the bundled full LSJ entry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          strongsLexiconProvider.overrideWith(
            (ref, hebrew) async => _bundled(hebrew: hebrew),
          ),
          lsjEntriesProvider.overrideWith(
            (ref) async => {'G25': '0\u0001ἀγαπάω\u0002\n1to love dearly'},
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showStrongsSheet(context, const StrongsId(false, 25)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    const title = 'Full LSJ entry (classical Greek)';
    expect(find.text(title), findsOneWidget);
    expect(find.textContaining('to love dearly'), findsNothing); // not opened
    await tester.ensureVisible(find.text(title));
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('to love dearly', findRichText: true),
      findsOneWidget,
    );
  });
}

void pendingTapTests() {
  group('PendingStrongsTap', () {
    test('take returns the noted word once', () {
      final pending = PendingStrongsTap();
      pending.note(const [StrongsId(true, 430)]);
      expect(pending.take(), const [StrongsId(true, 430)]);
      expect(pending.take(), isNull);
    });

    test('noting no word forgets an earlier one', () {
      final pending = PendingStrongsTap();
      pending.note(const [StrongsId(true, 430)]);
      pending.note(const []);
      expect(pending.take(), isNull);
    });
  });
}
