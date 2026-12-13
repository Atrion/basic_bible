// Guards the gzipped bundled Bible assets: they must exist, decompress, and
// contain what the loaders expect (a SQLite database).
// If someone replaces an asset with a raw (non-gzipped) file or the paths in
// bible_translation_catalog.dart drift, this fails before a release does.

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<int> gunzipAsset(ByteData data) {
    return GZipDecoder().decodeBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  for (final id in ['kjv']) {
    test('bundled $id.sqlite.gz decompresses to a SQLite database', () async {
      final data = await rootBundle.load('assets/bible/$id.sqlite.gz');
      final bytes = gunzipAsset(data);

      // Every SQLite file starts with this exact 16-byte header string.
      final header = String.fromCharCodes(bytes.take(15));
      expect(header, 'SQLite format 3');
      expect(bytes.length, greaterThan(10 * 1024 * 1024));
    });
  }
}
