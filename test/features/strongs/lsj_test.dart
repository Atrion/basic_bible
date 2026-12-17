import 'dart:io';

import 'package:basic_bible/src/features/strongs/data/strongs_lexicon.dart';
import 'package:basic_bible/src/features/strongs/models/lsj_markup.dart';
import 'package:flutter_test/flutter_test.dart';

const _entry =
    '0\u0001 ἀγαπάω\u0002\n'
    '2\u0001I\u0002 \u0001greet\u0002 \u000bpassive\u000c, '
    'ἀγαπᾶται\u0003Refs 5th c.BC+\u00055th c.BC: Pindarus “I.” 5(6).70\u0004:';

void main() {
  group('LSJ entry markup', () {
    test('reads paragraphs, levels, styles and citations', () {
      final paragraphs = parseLsjEntry(_entry);
      expect(paragraphs, hasLength(2));
      expect(paragraphs[0].level, 0);
      expect(paragraphs[0].runs.first.bold, isTrue);
      expect(paragraphs[0].runs.first.text.trim(), 'ἀγαπάω');
      expect(paragraphs[1].level, 2);
      final runs = paragraphs[1].runs;
      expect(runs.any((r) => r.italic && r.text == 'passive'), isTrue);
      final cite = runs.firstWhere((r) => r.isCitation);
      expect(cite.text, 'Refs 5th c.BC+');
      expect(cite.detail, contains('Pindarus'));
      expect(runs.last.text, ':');
      expect(runs.last.bold, isFalse);
    });

    test('an empty entry has no paragraphs', () {
      expect(parseLsjEntry(''), isEmpty);
    });
  });

  test('the bundled LSJ pack has an entry for common Greek words', () {
    final json = decodeStrongsBytesSync(
      File('assets/strongs/lsj.json.bz2').readAsBytesSync(),
    );
    final entries = json['e'] as Map<String, dynamic>;
    expect(entries.length, greaterThan(10000));
    for (final key in ['G25', 'G2316', 'G3056', 'G4102']) {
      final paragraphs = parseLsjEntry(entries[key] as String);
      expect(paragraphs, isNotEmpty, reason: key);
      expect(paragraphs.first.runs.first.bold, isTrue, reason: key);
    }
    // Citations survive with their detail.
    final cites = parseLsjEntry(
      entries['G25'] as String,
    ).expand((p) => p.runs).where((r) => r.isCitation);
    expect(cites, isNotEmpty);
  });
}
