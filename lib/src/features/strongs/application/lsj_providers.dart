import 'package:basic_bible/src/features/strongs/data/strongs_lexicon.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the full LSJ lexicon is bundled (built by `tool/strongs/build_lsj.py`).
const String kLsjAsset = '$kStrongsAssetDir/lsj.json.bz2';

/// The whole LSJ pack: `{Strong's key: entry markup}`. Decoded off the UI
/// thread the first time an entry is opened, then kept. Tests override this.
final lsjEntriesProvider = FutureProvider<Map<String, String>>((ref) async {
  final data = await rootBundle.load(kLsjAsset);
  final json = await decodeStrongsBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  final entries = json['e'] as Map<String, dynamic>;
  return {
    for (final item in entries.entries)
      if (item.value is String) item.key: item.value as String,
  };
});

/// The LSJ entry markup (see `parseLsjEntry`) for a Greek number, or null
/// when LSJ has no entry for it.
final lsjEntryProvider = FutureProvider.family<String?, StrongsId>((
  ref,
  id,
) async {
  if (id.isHebrew) return null;
  final entries = await ref.watch(lsjEntriesProvider.future);
  return entries[id.key];
});
