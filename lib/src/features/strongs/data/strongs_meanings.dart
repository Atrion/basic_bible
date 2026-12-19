import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:basic_bible/src/features/strongs/data/strongs_meanings_manifest.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:basic_bible/src/services/verified_download.dart';
import 'package:http/http.dart' as http;

/// What a language's meanings file holds (see [StrongsMeaningsData]).
enum StrongsMeaningsKind {
  /// The UBS open dictionaries' meanings, by Strong's number.
  ubs,

  /// STEPBible's glosses, translated (English gloss to translation).
  translatedGlosses,
}

/// One language's meanings file: published in `strongs/` of the public
/// Atrion/bible-data repository, downloaded the first time a word is looked
/// up in that language, and checked against its size and SHA-256 before it
/// is used. The list is [kStrongsMeaningsFiles], written by
/// `tool/strongs/write_meanings_manifest.py`.
class StrongsMeaningsFile {
  const StrongsMeaningsFile({
    required this.language,
    required this.kind,
    required this.size,
    required this.sha256,
  });

  /// The app language it is for, e.g. `es`.
  final String language;
  final StrongsMeaningsKind kind;

  /// Its size in bytes and SHA-256, as published.
  final int size;
  final String sha256;

  /// Where it is published (the repository's main branch; the size and
  /// SHA-256 below decide whether a download is accepted).
  Uri get url => Uri.parse(
    'https://raw.githubusercontent.com/$kStrongsMeaningsRepository/'
    '$kStrongsMeaningsRef/$kStrongsMeaningsFolder/meanings_$language.json.gz',
  );

  /// Identifies this file's contents, to tell whether a saved copy is this one.
  String get version => sha256;
}

/// The meanings file for [language], or null when there is none (English,
/// or a language without one).
StrongsMeaningsFile? strongsMeaningsFileFor(String language) =>
    kStrongsMeaningsFiles[language];

/// A downloaded meanings file, decoded.
///
/// The file is gzipped JSON, one of:
/// - `{"source": "ubs", "senses": {"H7225": [["principio", "punto en el
///   tiempo …"]], …}}`: the UBS dictionaries' meanings, each `[gloss]` or
///   `[gloss, definition]`;
/// - `{"source": "stepbible-glosses", "glosses": {"first: beginning":
///   "erster: Anfang", …}}`: STEPBible's glosses translated.
///
/// Anything else is refused with a [FormatException], so a file in a newer
/// format is never half-read.
class StrongsMeaningsData {
  const StrongsMeaningsData._({required this.senses, required this.glosses});

  /// UBS meanings by Strong's number (`H7225`).
  final Map<String, List<StrongsSense>> senses;

  /// English gloss to translated gloss.
  final Map<String, String> glosses;

  StrongsMeaningsKind get kind => senses.isNotEmpty
      ? StrongsMeaningsKind.ubs
      : StrongsMeaningsKind.translatedGlosses;

  /// [entry] with this file's meanings, when it has any for it.
  StrongsEntry localize(StrongsEntry entry) => localizeStrongsEntry(
    entry,
    ubsSenses: senses[entry.id.key],
    glossTranslations: glosses,
  );

  static StrongsMeaningsData decode(List<int> gzip) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(const GZipDecoder().decodeBytes(gzip)));
    } on Object catch (error) {
      throw FormatException('Not a meanings file: $error');
    }
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Not a meanings file');
    }
    switch (json['source']) {
      case 'ubs':
        final raw = json['senses'];
        if (raw is! Map<String, dynamic> || raw.isEmpty) {
          throw const FormatException('A UBS meanings file without senses');
        }
        final senses = <String, List<StrongsSense>>{};
        for (final MapEntry(:key, :value) in raw.entries) {
          if (StrongsId.tryParse(key)?.key != key || value is! List) continue;
          final list = [
            ...value.map(StrongsSense.fromJson).whereType<StrongsSense>(),
          ];
          if (list.isNotEmpty) senses[key] = list;
        }
        if (senses.isEmpty) {
          throw const FormatException('A UBS meanings file without senses');
        }
        return StrongsMeaningsData._(senses: senses, glosses: const {});
      case 'stepbible-glosses':
        final raw = json['glosses'];
        if (raw is! Map<String, dynamic> || raw.isEmpty) {
          throw const FormatException('A glosses file without glosses');
        }
        return StrongsMeaningsData._(
          senses: const {},
          glosses: {
            for (final MapEntry(:key, :value) in raw.entries)
              if (value is String && value.trim().isNotEmpty) key: value.trim(),
          },
        );
      default:
        throw FormatException('Unknown meanings file: ${json['source']}');
    }
  }
}

/// Downloads meanings files, checked against the manifest.
class StrongsMeaningsDownloader {
  StrongsMeaningsDownloader({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  /// The largest file accepted. The published ones are about 1 MB.
  static const int maxBytes = 8 * 1024 * 1024;

  /// The bytes of [file], or an error (offline, a wrong size or checksum).
  Future<Uint8List> download(StrongsMeaningsFile file) => fetchVerifiedHttps(
    file.url,
    client: _client,
    maxBytes: maxBytes,
    expectedSize: file.size,
    expectedSha256: file.sha256,
  );
}
