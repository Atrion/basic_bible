/// One selected verse, ready to be written out by [formatVersesForCopy].
class CopiedVerse {
  const CopiedVerse({
    required this.bookOrder,
    required this.bookName,
    required this.chapter,
    required this.verse,
    this.text,
  });

  /// Position of the book in the translation, so books keep their order.
  final int bookOrder;
  final String bookName;
  final int chapter;
  final int verse;

  /// Null when the verse could not be loaded.
  final String? text;
}

/// The text the Copy and Share buttons produce for selected verses:
///
///     Genesis 1:6-8 KJV
///     [6] And God said, ...
///     [7] And God made ...
///     [8] And God called ...
///
/// Always in Bible order, whatever order the verses were tapped in. Each book
/// is its own block (blank line between); a block over several chapters
/// reads "Genesis 1:31; 2:1-3 KJV" and numbers its lines "[1:31]", "[2:1]".
String formatVersesForCopy(
  List<CopiedVerse> verses, {
  required String translationLabel,
}) {
  final sorted = [...verses]
    ..sort((a, b) {
      final byBook = a.bookOrder.compareTo(b.bookOrder);
      if (byBook != 0) return byBook;
      final byChapter = a.chapter.compareTo(b.chapter);
      return byChapter != 0 ? byChapter : a.verse.compareTo(b.verse);
    });

  final blocks = <String>[];
  var start = 0;
  while (start < sorted.length) {
    var end = start;
    while (end < sorted.length &&
        sorted[end].bookOrder == sorted[start].bookOrder &&
        sorted[end].bookName == sorted[start].bookName) {
      end++;
    }
    blocks.add(
      _block(sorted.sublist(start, end), translationLabel: translationLabel),
    );
    start = end;
  }
  return blocks.join('\n\n');
}

String _block(List<CopiedVerse> verses, {required String translationLabel}) {
  // Drop a verse selected twice.
  final unique = <CopiedVerse>[];
  for (final verse in verses) {
    if (unique.isNotEmpty &&
        unique.last.chapter == verse.chapter &&
        unique.last.verse == verse.verse) {
      continue;
    }
    unique.add(verse);
  }

  final chapters = <int, List<CopiedVerse>>{};
  for (final verse in unique) {
    chapters.putIfAbsent(verse.chapter, () => []).add(verse);
  }
  final severalChapters = chapters.length > 1;

  final parts = <String>[];
  for (final entry in chapters.entries) {
    final ranges = <String>[];
    var i = 0;
    final list = entry.value;
    while (i < list.length) {
      var j = i;
      while (j + 1 < list.length && list[j + 1].verse == list[j].verse + 1) {
        j++;
      }
      ranges.add(
        j == i ? '${list[i].verse}' : '${list[i].verse}-${list[j].verse}',
      );
      i = j + 1;
    }
    parts.add('${entry.key}:${ranges.join(',')}');
  }

  final label = translationLabel.trim();
  final header =
      '${unique.first.bookName} ${parts.join('; ')}'
      '${label.isEmpty ? '' : ' $label'}';
  final lines = [
    for (final verse in unique)
      '[${severalChapters ? '${verse.chapter}:' : ''}${verse.verse}]'
          '${verse.text == null || verse.text!.trim().isEmpty ? '' : ' ${verse.text!.trim()}'}',
  ];
  return [header, ...lines].join('\n');
}
