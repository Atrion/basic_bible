import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show BZip2Decoder;
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

/// Folder of the bundled Strong's data. Everything in it is bzip2-compressed
/// JSON, built by `tool/strongs/` from public-domain Strong's text and
/// STEP Bible (CC BY 4.0). Bundled so lookups work offline and on the web.
const String kStrongsAssetDir = 'assets/strongs';

/// Decodes bzip2-compressed JSON (an object) off the UI thread.
Future<Map<String, dynamic>> decodeStrongsBytes(List<int> compressed) =>
    compute(_decodeJsonObject, Uint8List.fromList(compressed));

/// Same as [decodeStrongsBytes], on this thread (tests and small files).
Map<String, dynamic> decodeStrongsBytesSync(List<int> compressed) =>
    _decodeJsonObject(Uint8List.fromList(compressed));

Map<String, dynamic> _decodeJsonObject(Uint8List compressed) {
  final bytes = BZip2Decoder().decodeBytes(compressed);
  return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
}

Future<Uint8List> _loadAsset(String name) async {
  final data = await rootBundle.load('$kStrongsAssetDir/$name');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// One testament's dictionary: Hebrew (H1-H8674) or Greek (G1-G5624). Entries
/// are parsed on first use, not up front.
class StrongsLexicon {
  StrongsLexicon(this._raw);

  final Map<String, dynamic> _raw;
  final Map<String, StrongsEntry> _parsed = {};

  factory StrongsLexicon.fromBytes(List<int> compressed) =>
      StrongsLexicon(decodeStrongsBytesSync(compressed));

  static Future<StrongsLexicon> loadBundled({required bool hebrew}) async {
    final bytes = await _loadAsset('lexicon_${hebrew ? 'h' : 'g'}.json.bz2');
    return StrongsLexicon(await decodeStrongsBytes(bytes));
  }

  int get length => _raw.length;

  StrongsEntry? lookup(StrongsId id) {
    final cached = _parsed[id.key];
    if (cached != null) return cached;
    final json = _raw[id.key];
    if (json is! Map<String, dynamic>) return null;
    return _parsed[id.key] = StrongsEntry.fromJson(id, json);
  }
}

/// The words of one book in the original language, with their parsing.
class StrongsBookWords {
  StrongsBookWords(this._codes, this._verses);

  final Map<String, dynamic> _codes;
  final Map<String, dynamic> _verses;

  factory StrongsBookWords.fromJson(Map<String, dynamic> json) =>
      StrongsBookWords(
        json['c'] as Map<String, dynamic>,
        json['v'] as Map<String, dynamic>,
      );

  static Future<StrongsBookWords?> loadBundled(String bookId) async {
    try {
      final bytes = await _loadAsset('words/${bookId.toUpperCase()}.json.bz2');
      return StrongsBookWords.fromJson(await decodeStrongsBytes(bytes));
    } catch (_) {
      // A book with no data (apocrypha, say) simply has no parsing to show.
      return null;
    }
  }

  /// Words of [chapter]:[verse] in reading order. Each is
  /// `id|form|transliteration|code|gloss|editions|variants` in the file; the last
  /// three are optional (editions are `+`-separated).
  List<StrongsVerseWord> wordsOf(int chapter, int verse) {
    final raw = _verses['$chapter.$verse'];
    if (raw is! String) return const [];
    final words = <StrongsVerseWord>[];
    for (final item in raw.split(';')) {
      final parts = item.split('|');
      if (parts.length < 4) continue;
      final id = StrongsId.tryParse(parts[0]);
      if (id == null) continue;
      words.add(
        StrongsVerseWord(
          id: id,
          form: parts[1],
          transliteration: parts[2],
          parsing: (_codes[parts[3]] as String?) ?? '',
          gloss: parts.length > 4 ? parts[4] : '',
          editions: parts.length > 5 && parts[5].isNotEmpty
              ? parts[5].split('+')
              : const [],
          variants: parts.length > 6 ? parts[6] : '',
        ),
      );
    }
    return words;
  }
}

/// People and places, found by the Strong's numbers they are written with.
class StrongsNames {
  StrongsNames(this._records, this._byId);

  final List<dynamic> _records;
  final Map<String, dynamic> _byId;

  factory StrongsNames.fromJson(Map<String, dynamic> json) => StrongsNames(
    json['r'] as List<dynamic>,
    json['i'] as Map<String, dynamic>,
  );

  static Future<StrongsNames> loadBundled() async {
    final bytes = await _loadAsset('names.json.bz2');
    return StrongsNames.fromJson(await decodeStrongsBytes(bytes));
  }

  List<StrongsName> lookup(StrongsId id) {
    final indexes = _byId[id.key];
    if (indexes is! List) return const [];
    return [
      for (final index in indexes)
        if (index is int && index >= 0 && index < _records.length)
          StrongsName.fromJson(_records[index] as Map<String, dynamic>),
    ];
  }
}
