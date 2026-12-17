import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show BZip2Decoder;
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Where the bundled table is (built by
/// `tool/versification/build_versification.py` from STEP Bible's TVTMS,
/// CC BY 4.0, Tyndale House).
const String kVersificationAsset = 'assets/versification/tvtms.json.bz2';

/// How a Bible numbers its chapters and verses. English (KJV, NRSV and nearly
/// every English Bible) is the standard the others are mapped to.
enum Versification {
  english('E'),
  hebrew('H'),
  latin('L'),
  greek('G'),

  /// Greek (Septuagint) numbering with Psalm titles left unnumbered.
  greekTitleSeparate('T');

  const Versification(this.code);

  final String code;

  static Versification fromCode(String? code) => values.firstWhere(
    (v) => v.code == code,
    orElse: () => Versification.english,
  );
}

/// One run of verses: [first]-[last] of [chapter] in a tradition lines up
/// with [englishFirst]-[englishLast] of [englishChapter] in English. A Psalm
/// title that a tradition folds into verse 1 only goes one way ([use]).
class _Run {
  const _Run(
    this.book,
    this.chapter,
    this.first,
    this.last,
    this.englishBook,
    this.englishChapter,
    this.englishFirst,
    this.englishLast,
    this.use,
  );

  factory _Run.fromJson(List<dynamic> row) => _Run(
    row[0] as String,
    row[1] as int,
    row[2] as int,
    row[3] as int,
    row[4] as String,
    row[5] as int,
    row[6] as int,
    row[7] as int,
    row.length > 8 ? row[8] as int : 3,
  );

  final String book;
  final int chapter;
  final int first;
  final int last;
  final String englishBook;
  final int englishChapter;
  final int englishFirst;
  final int englishLast;

  /// 1: usable from the tradition to English, 2: from English, 3: both.
  final int use;

  int get span => last - first;
  int get englishSpan => englishLast - englishFirst;
}

/// A chapter and verse; verse 0 is a Psalm title that English Bibles leave
/// unnumbered.
typedef VerseNumber = ({String bookId, int chapter, int verse});

/// Maps verse numbers between the English, Hebrew, Latin and Greek
/// traditions, and says which tradition each downloadable Bible follows.
///
/// Where the traditions split or join verses (one verse becomes two, say),
/// the position is matched proportionally, so the result is the closest verse,
/// never a verse in the wrong chapter.
class VersificationTable {
  VersificationTable._(this._byTradition, this._byEnglish, this._bibles);

  /// A table that changes nothing (everything is English numbering).
  factory VersificationTable.empty() => VersificationTable._({}, {}, {});

  factory VersificationTable.fromJson(Map<String, dynamic> json) {
    final byTradition = <Versification, Map<String, List<_Run>>>{};
    final byEnglish = <Versification, Map<String, List<_Run>>>{};
    final rows = (json['rows'] as Map<String, dynamic>?) ?? const {};
    for (final entry in rows.entries) {
      final tradition = Versification.fromCode(entry.key);
      if (tradition == Versification.english) continue;
      final own = byTradition[tradition] = {};
      final english = byEnglish[tradition] = {};
      for (final row in entry.value as List<dynamic>) {
        final run = _Run.fromJson(row as List<dynamic>);
        (own['${run.book}.${run.chapter}'] ??= []).add(run);
        (english['${run.englishBook}.${run.englishChapter}'] ??= []).add(run);
      }
    }
    final bibles = <String, Map<String, Versification>>{};
    final raw = (json['bibles'] as Map<String, dynamic>?) ?? const {};
    for (final entry in raw.entries) {
      bibles[entry.key] = {
        for (final book in (entry.value as Map<String, dynamic>).entries)
          book.key: Versification.fromCode(book.value as String),
      };
    }
    return VersificationTable._(byTradition, byEnglish, bibles);
  }

  /// Reads the bundled table.
  static Future<VersificationTable> loadBundled() async {
    final data = await rootBundle.load(kVersificationAsset);
    return VersificationTable.fromBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  factory VersificationTable.fromBytes(List<int> compressed) {
    final bytes = BZip2Decoder().decodeBytes(Uint8List.fromList(compressed));
    return VersificationTable.fromJson(
      jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
    );
  }

  final Map<Versification, Map<String, List<_Run>>> _byTradition;
  final Map<Versification, Map<String, List<_Run>>> _byEnglish;
  final Map<String, Map<String, Versification>> _bibles;

  /// The numbering [translationId] uses for [bookId]. Bibles the table does
  /// not know, including the bundled KJV, use English numbering.
  Versification traditionOf(String translationId, String bookId) {
    final profile = _bibles[translationId];
    if (profile == null) return Versification.english;
    return profile[bookId.toUpperCase()] ??
        profile['*'] ??
        Versification.english;
  }

  /// [verse] as numbered in [from], in English numbering.
  VerseNumber toEnglish(VerseNumber verse, Versification from) {
    if (from == Versification.english) return verse;
    final book = verse.bookId.toUpperCase();
    final runs = _byTradition[from]?['$book.${verse.chapter}'];
    if (runs == null) return verse;
    _Run? best;
    for (final run in runs) {
      if (run.use & 1 == 0) continue;
      if (verse.verse < run.first || verse.verse > run.last) continue;
      // The tightest run wins where TVTMS lists a wider variant as well.
      if (best == null || run.span < best.span) best = run;
    }
    if (best == null) return verse;
    return (
      bookId: best.englishBook,
      chapter: best.englishChapter,
      verse: _proportional(
        verse.verse - best.first,
        best.last - best.first + 1,
        best.englishFirst,
        best.englishLast - best.englishFirst + 1,
      ),
    );
  }

  /// English-numbered [verse] as numbered in [to].
  VerseNumber fromEnglish(VerseNumber verse, Versification to) {
    if (to == Versification.english) return verse;
    final book = verse.bookId.toUpperCase();
    final runs = _byEnglish[to]?['$book.${verse.chapter}'];
    if (runs == null) return verse;
    _Run? best;
    for (final run in runs) {
      if (run.use & 2 == 0) continue;
      if (verse.verse < run.englishFirst || verse.verse > run.englishLast) {
        continue;
      }
      if (best == null || run.englishSpan < best.englishSpan) best = run;
    }
    if (best == null) return verse;
    return (
      bookId: best.book,
      chapter: best.chapter,
      verse: _proportional(
        verse.verse - best.englishFirst,
        best.englishLast - best.englishFirst + 1,
        best.first,
        best.last - best.first + 1,
      ),
    );
  }

  /// [reference] (read in [fromTranslation]) as it is numbered in
  /// [toTranslation]. A chapter-only reference is moved by its first verse.
  /// Never returns verse 0 (a Psalm title) for English numbering.
  BibleReference convert(
    BibleReference reference, {
    required String fromTranslation,
    required String toTranslation,
  }) {
    final from = traditionOf(fromTranslation, reference.bookId);
    final to = traditionOf(toTranslation, reference.bookId);
    if (from == to) return reference;
    final moved = fromEnglish(
      toEnglish((
        bookId: reference.bookId,
        chapter: reference.chapter,
        verse: reference.verse ?? 1,
      ), from),
      to,
    );
    final verse = reference.verse == null
        ? null
        : (moved.verse < 1 && to == Versification.english ? 1 : moved.verse);
    return BibleReference(
      bookId: _sameCase(reference.bookId, moved.bookId),
      chapter: moved.chapter,
      verse: verse,
    );
  }

  /// [range] (read in [fromTranslation]) as it is numbered in
  /// [toTranslation]: both ends move, so "Joel 3:1-5" in a Hebrew Bible
  /// becomes "Joel 2:28-32" in an English one.
  BibleReferenceRange convertRange(
    BibleReferenceRange range, {
    required String fromTranslation,
    required String toTranslation,
  }) {
    if (traditionOf(fromTranslation, range.bookId) ==
        traditionOf(toTranslation, range.bookId)) {
      return range;
    }
    final start = convert(
      range.start,
      fromTranslation: fromTranslation,
      toTranslation: toTranslation,
    );
    final end = convert(
      BibleReference(
        bookId: range.bookId,
        chapter: range.endChapter,
        verse: range.isWholeChapter ? null : (range.endVerse ?? range.start.verse),
      ),
      fromTranslation: fromTranslation,
      toTranslation: toTranslation,
    );
    if (end.bookId != start.bookId || end.chapter < start.chapter) {
      return BibleReferenceRange.single(start);
    }
    final startVerse = start.verse;
    var endVerse = end.verse;
    if (end.chapter == start.chapter &&
        startVerse != null &&
        endVerse != null &&
        endVerse < startVerse) {
      endVerse = startVerse;
    }
    return BibleReferenceRange(
      start: start,
      endChapter: end.chapter == start.chapter ? null : end.chapter,
      endVerse: endVerse,
    );
  }

  /// [reference] read in [translationId], in English numbering (what the
  /// Strong's word data and the people-and-places data use). A Psalm title
  /// stays verse 0, which is how that data keys it.
  BibleReference toEnglishReference(
    BibleReference reference,
    String translationId,
  ) {
    return _english(reference, traditionOf(translationId, reference.bookId));
  }

  BibleReference _english(BibleReference reference, Versification from) {
    final moved = toEnglish((
      bookId: reference.bookId,
      chapter: reference.chapter,
      verse: reference.verse ?? 1,
    ), from);
    return BibleReference(
      bookId: _sameCase(reference.bookId, moved.bookId),
      chapter: moved.chapter,
      verse: reference.verse == null ? null : moved.verse,
    );
  }

  static int _proportional(int offset, int fromLength, int start, int length) {
    if (fromLength == length) return start + offset;
    final scaled = offset * length ~/ fromLength;
    return start + (scaled < length ? scaled : length - 1);
  }

  /// Keeps the caller's spelling of a book id when the book did not change.
  static String _sameCase(String original, String book) =>
      original.toUpperCase() == book ? original : book;
}
