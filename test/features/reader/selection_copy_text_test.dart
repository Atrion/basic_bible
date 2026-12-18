import 'package:basic_bible/src/features/reader/application/selection_copy_text.dart';
import 'package:flutter_test/flutter_test.dart';

CopiedVerse _v(int chapter, int verse, String? text, {int book = 0}) =>
    CopiedVerse(
      bookOrder: book,
      bookName: book == 0 ? 'Genesis' : 'Exodus',
      chapter: chapter,
      verse: verse,
      text: text,
    );

void main() {
  test('one verse: header with translation, then [n] text', () {
    expect(
      formatVersesForCopy([
        _v(1, 6, '¶ And God said.'),
      ], translationLabel: 'KJV'),
      'Genesis 1:6 KJV\n[6] ¶ And God said.',
    );
  });

  test('verses are in Bible order, not the order tapped', () {
    final text = formatVersesForCopy([
      _v(1, 6, 'six'),
      _v(1, 8, 'eight'),
      _v(1, 7, 'seven'),
    ], translationLabel: 'KJV');
    expect(text, 'Genesis 1:6-8 KJV\n[6] six\n[7] seven\n[8] eight');
  });

  test('gaps make separate ranges; a verse tapped twice appears once', () {
    final text = formatVersesForCopy([
      _v(1, 10, 'ten'),
      _v(1, 6, 'six'),
      _v(1, 7, 'seven'),
      _v(1, 6, 'six'),
    ], translationLabel: 'KJV');
    expect(text, 'Genesis 1:6-7,10 KJV\n[6] six\n[7] seven\n[10] ten');
  });

  test('several chapters and books', () {
    final text = formatVersesForCopy([
      _v(2, 1, 'b', book: 1),
      _v(2, 1, 'c'),
      _v(1, 31, 'a'),
    ], translationLabel: 'KJV');
    expect(
      text,
      'Genesis 1:31; 2:1 KJV\n[1:31] a\n[2:1] c\n\nExodus 2:1 KJV\n[1] b',
    );
  });

  test('a verse that could not be loaded keeps its number', () {
    expect(
      formatVersesForCopy([_v(1, 1, null)], translationLabel: ''),
      'Genesis 1:1\n[1]',
    );
  });
}
