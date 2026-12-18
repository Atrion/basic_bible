import 'package:basic_bible/src/features/strongs/data/strongs_lexicon.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Gives an ESV the reader imported themselves its Strong's numbers.
///
/// STEP Bible's ESV tagging (TTESV, Tyndale House, CC BY-NC 4.0) names the
/// Strong's number of the word at each position of a verse. It holds none of
/// the ESV's words: the ESV is Crossway's, and this app neither bundles nor
/// downloads it. So the tags are only applied to an ESV file the reader brings
/// (Versions > Import), at import time, and only to a verse whose word count
/// fits the tags. A verse that does not fit is left exactly as it was.
///
/// Words are counted the way the tag file counts them: runs of text between
/// spaces that contain a letter, so punctuation never counts and "Gen 1:1" is
/// In(1) the(2) beginning(3) God(4) created(5) ... A number the ESV prints as
/// digits ("130 years") is not counted as a word; the file tags it by its own
/// value instead, so "Gen 5:3" is lived(4) 130 years(5).

/// Whether an imported Bible looks like the ESV, by its id or name.
bool looksLikeEsv({required String id, required String name}) {
  final lowerId = id.toLowerCase().trim();
  if (lowerId == 'esv' || RegExp(r'^esv[^a-z]').hasMatch(lowerId)) return true;
  final lowerName = name.toLowerCase();
  return lowerName.contains('english standard version') ||
      RegExp(r'\besv\b').hasMatch(lowerName);
}

/// STEP's ESV tags: for each verse, which Strong's numbers sit on which word.
class EsvTags {
  EsvTags(this._books);

  factory EsvTags.fromBytes(List<int> compressed) =>
      EsvTags(decodeStrongsBytesSync(compressed));

  static Future<EsvTags> loadBundled() async {
    final data = await rootBundle.load('$kStrongsAssetDir/esv_tags.json.bz2');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    return EsvTags(await decodeStrongsBytes(bytes));
  }

  final Map<String, dynamic> _books;

  /// Strong's numbers (`H7225`, `G976`) by 1-based word position, or `null`
  /// when STEP has no tags for the verse.
  Map<int, List<String>>? positionsOf(String bookId, int chapter, int verse) {
    final book = _books[bookId.toUpperCase()];
    if (book is! Map) return null;
    final raw = book['$chapter.$verse'];
    if (raw is! String) return null;
    final positions = <int, List<String>>{};
    for (final item in raw.split(';')) {
      final colon = item.indexOf(':');
      if (colon < 0) continue;
      final ids = item.substring(colon + 1).split('+');
      for (final part in item.substring(0, colon).split('+')) {
        final position = int.tryParse(part);
        if (position == null) continue;
        final list = positions.putIfAbsent(position, () => []);
        for (final id in ids) {
          if (!list.contains(id)) list.add(id);
        }
      }
    }
    return positions.isEmpty ? null : positions;
  }

  /// Strong's numbers of numbers printed as digits, by their value ("130"; a
  /// number with a comma is "46+00" for 46,500 and "1+75" for 1,775: its first
  /// group, then the last two digits of the second).
  Map<String, List<String>> numeralsOf(String bookId, int chapter, int verse) {
    final book = _books[bookId.toUpperCase()];
    final raw = book is Map ? book['$chapter.$verse'] : null;
    final numerals = <String, List<String>>{};
    if (raw is! String) return numerals;
    for (final item in raw.split(';')) {
      final colon = item.indexOf(':');
      if (colon < 0 || !item.startsWith('n')) continue;
      final list = numerals.putIfAbsent(item.substring(1, colon), () => []);
      for (final id in item.substring(colon + 1).split('+')) {
        if (!list.contains(id)) list.add(id);
      }
    }
    return numerals;
  }
}

/// Tags the books of an imported ESV, or returns them unchanged when the file
/// is not an ESV or the tags cannot be loaded.
Future<List<BibleBook>> tagEsvIfNeeded({
  required String id,
  required String name,
  required List<BibleBook> books,
}) async {
  if (!looksLikeEsv(id: id, name: name)) return books;
  try {
    return tagEsvBooks(books, await EsvTags.loadBundled());
  } catch (_) {
    return books;
  }
}

List<BibleBook> tagEsvBooks(List<BibleBook> books, EsvTags tags) {
  return [
    for (final book in books)
      book.copyWith(
        chapters: [
          for (final chapter in book.chapters)
            chapter.copyWith(
              verses: [
                for (final verse in chapter.verses)
                  _tagged(book.id, chapter.number, verse, tags),
              ],
            ),
        ],
      ),
  ];
}

BibleVerse _tagged(String bookId, int chapter, BibleVerse verse, EsvTags tags) {
  final positions = tags.positionsOf(bookId, chapter, verse.number);
  if (positions == null) return verse;
  final spans = tagVerseSpans(
    verse,
    positions,
    numerals: tags.numeralsOf(bookId, chapter, verse.number),
  );
  return spans == null ? verse : verse.copyWith(spans: spans);
}

// Candidate words: no spaces, at least one letter or digit. Pure numbers are
// then set aside (see [_isNumeral]).
final RegExp _wordPattern = RegExp(r'[^\s]*[\p{L}\p{N}][^\s]*', unicode: true);
final RegExp _notAlphanumeric = RegExp(r'[^\p{L}\p{N}]', unicode: true);

/// The key of a token made only of digits, else null: "130" for "130,", "35"
/// for "(35)", and "46+00" for "46,500" (see [EsvTags.numeralsOf]).
String? _numeralKey(String token) {
  final trimmed = token.replaceAll(
    RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true),
    '',
  );
  final groups = trimmed.split(',');
  if (groups.any((g) => !RegExp(r'^\d+$').hasMatch(g))) return null;
  if (groups.length == 1) return int.parse(groups.first).toString();
  final last = groups.last.padLeft(2, '0');
  return '${int.parse(groups.first)}+${last.substring(last.length - 2)}';
}

// The same with an em or en dash also ending a word ("grace—and").
final RegExp _wordPatternSplittingDashes = RegExp(
  r'[^\s\u2013\u2014]*[\p{L}\p{N}][^\s\u2013\u2014]*',
  unicode: true,
);

const _markerKeys = ['footnoteMarkers', 'referenceMarkers'];

/// [verse]'s spans with the Strong's numbers of [positions] put on their
/// words, or `null` when the verse should be left alone: it already has
/// Strong's numbers, or it has fewer words than the tags expect.
List<BibleVerseSpan>? tagVerseSpans(
  BibleVerse verse,
  Map<int, List<String>> positions, {
  Map<String, List<String>> numerals = const {},
}) {
  final source = verse.spans.isEmpty
      ? [
          BibleVerseSpan(
            text: verse.text,
            kind: BibleVerseSpanKind.normal,
            metadata: const {},
          ),
        ]
      : verse.spans;
  if (source.any(
    (span) =>
        span.metadata.containsKey('strongs') ||
        span.metadata.containsKey('strong'),
  )) {
    return null;
  }

  final full = source.map((span) => span.text).join();
  final highest = positions.keys.reduce((a, b) => a > b ? a : b);
  // Words in order, numbers printed as digits kept apart.
  (List<RegExpMatch>, List<RegExpMatch>) split(Iterable<RegExpMatch> all) {
    final wordMatches = <RegExpMatch>[];
    final numberMatches = <RegExpMatch>[];
    for (final match in all) {
      (_numeralKey(match.group(0)!) == null ? wordMatches : numberMatches).add(
        match,
      );
    }
    return (wordMatches, numberMatches);
  }

  var (words, numbers) = split(_wordPattern.allMatches(full));
  if (words.length < highest) {
    (words, numbers) = split(_wordPatternSplittingDashes.allMatches(full));
  }
  if (words.length < highest) return null;

  // Tagged stretches of [full], in order: [start, end, ids].
  final tagged = <(int, int, List<String>)>[];
  for (var i = 0; i < words.length; i++) {
    final ids = positions[i + 1];
    if (ids != null) tagged.add((words[i].start, words[i].end, ids));
  }
  for (final number in numbers) {
    final ids = numerals[_numeralKey(number.group(0)!)!];
    if (ids != null) tagged.add((number.start, number.end, ids));
  }
  if (tagged.isEmpty) return null;
  tagged.sort((a, b) => a.$1.compareTo(b.$1));

  final result = <BibleVerseSpan>[];
  var offset = 0;
  for (final span in source) {
    final start = offset;
    final end = offset + span.text.length;
    offset = end;

    final pieces = <(int, int, List<String>?)>[];
    var cursor = start;
    for (final (from, to, ids) in tagged) {
      if (to <= start || from >= end) continue;
      final a = from < start ? start : from;
      final b = to > end ? end : to;
      if (a > cursor) pieces.add((cursor, a, null));
      pieces.add((a, b, ids));
      cursor = b;
    }
    if (pieces.isEmpty) {
      result.add(span);
      continue;
    }
    if (cursor < end) pieces.add((cursor, end, null));

    final base = {
      for (final entry in span.metadata.entries)
        if (!_markerKeys.contains(entry.key)) entry.key: entry.value,
    };
    for (var i = 0; i < pieces.length; i++) {
      final (a, b, ids) = pieces[i];
      final isLast = i == pieces.length - 1;
      final metadata = {
        ...base,
        // Footnote and cross-reference markers belong after the last piece.
        if (isLast)
          for (final key in _markerKeys)
            if (span.metadata.containsKey(key)) key: span.metadata[key]!,
        if (ids != null) 'strongs': ids.join(' '),
      };
      result.add(
        BibleVerseSpan(
          text: full.substring(a, b),
          kind: ids != null && span.kind == BibleVerseSpanKind.normal
              ? BibleVerseSpanKind.word
              : span.kind,
          metadata: metadata,
        ),
      );
    }
  }
  return result;
}
