import 'dart:typed_data';

import 'package:basic_bible/src/features/settings/application/view_models/language_view_model.dart';
import 'package:basic_bible/src/features/strongs/application/strongs_providers.dart';
import 'package:basic_bible/src/features/strongs/data/strongs_meanings.dart';
import 'package:basic_bible/src/features/strongs/data/strongs_meanings_store.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final strongsMeaningsDownloaderProvider = Provider<StrongsMeaningsDownloader>(
  (ref) => StrongsMeaningsDownloader(),
);

/// The meanings file of the app's [language] (`es`), from the copy saved on
/// the device or, the first time, downloaded. Null for a language without a
/// file (English). A failed download (offline) is an error, which the next
/// look-up tries again: the provider is dropped as soon as nothing watches
/// it, and kept only after it has succeeded.
final strongsMeaningsProvider = FutureProvider.autoDispose
    .family<StrongsMeaningsData?, String>((ref, language) async {
      final file = strongsMeaningsFileFor(language);
      if (file == null) return null;
      final data = await loadStrongsMeanings(
        file,
        downloader: ref.read(strongsMeaningsDownloaderProvider),
      );
      ref.keepAlive();
      return data;
    });

/// Reads [file] from the copy saved on the device (checked against its
/// checksum) or downloads and saves it.
Future<StrongsMeaningsData> loadStrongsMeanings(
  StrongsMeaningsFile file, {
  required StrongsMeaningsDownloader downloader,
  Future<Uint8List?> Function(String name) read = readSavedStrongsMeanings,
  Future<void> Function(String name, Uint8List bytes) save =
      saveStrongsMeanings,
}) async {
  final name = 'meanings_${file.language}_${file.version.substring(0, 12)}.gz';
  final saved = await read(name);
  if (saved != null && sha256.convert(saved).toString() == file.sha256) {
    try {
      return StrongsMeaningsData.decode(saved);
    } on FormatException {
      // Fall through to a fresh download.
    }
  }
  final bytes = await downloader.download(file);
  final data = StrongsMeaningsData.decode(bytes);
  await save(name, bytes);
  return data;
}

/// The dictionary entry for [id] in the app's language: the bundled English
/// entry at once, and the same entry with its meanings in the reader's
/// language when that language's file is ready (it is downloaded on first
/// use; offline, or while it downloads, the English meanings stay).
final strongsLocalEntryProvider = Provider.autoDispose
    .family<AsyncValue<StrongsEntry?>, StrongsId>((ref, id) {
      final base = ref.watch(strongsEntryProvider(id));
      final language = ref.watch(languageProvider);
      final meanings = ref.watch(strongsMeaningsProvider(language));
      final data = meanings.asData?.value;
      return base.whenData(
        (entry) => entry == null || data == null ? entry : data.localize(entry),
      );
    });
