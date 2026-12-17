import 'package:basic_bible/src/features/versification/data/versification_table.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bundled verse-numbering table (a few KB), loaded on first use. If it
/// cannot be read the app carries on with English numbering everywhere.
final versificationTableProvider = FutureProvider<VersificationTable>((
  ref,
) async {
  try {
    return await VersificationTable.loadBundled();
  } catch (_) {
    return VersificationTable.empty();
  }
});
