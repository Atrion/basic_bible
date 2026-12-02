import 'dart:convert';

import 'package:basic_bible/src/features/prayer/application/prayer_providers.dart';
import 'package:basic_bible/src/features/prayer/models/prayer_item.dart';
import 'package:basic_bible/src/features/reader/data/reader_position_keys.dart';
import 'package:basic_bible/src/features/settings/application/synced_settings.dart';
import 'package:basic_bible/src/features/sync/application/view_models/sync_view_models.dart';
import 'package:basic_bible/src/features/sync/data/sync_usage.dart';
import 'package:basic_bible/src/services/app_database.dart';
import 'package:basic_bible/src/services/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final driveUsageApiProvider = Provider<GoogleDriveUsageApi>(
  (ref) => GoogleDriveUsageApi(ref.watch(driveHttpClientProvider)),
);

/// What is in the user's Drive, per kind of data. Null when not signed in.
/// Refreshes after every sync.
final syncUsageProvider = FutureProvider.autoDispose<SyncUsageReport?>((
  ref,
) async {
  final sync = ref.watch(syncControllerProvider);
  if (!sync.isSignedIn || sync.isSyncing) return null;
  final token = await ref.read(googleAuthServiceProvider).getAccessToken();
  return categorizeUsage(await ref.read(driveUsageApiProvider).list(token));
});

final annotationStorageSummaryProvider =
    FutureProvider.autoDispose<AnnotationStorageSummary>((ref) {
      ref.watch(syncControllerProvider.select((s) => s.lastSyncedAt));
      return ref.read(appDatabaseProvider).getAnnotationStorageSummary();
    });

/// How much of one synced kind is stored on this device.
class LocalItemFacts {
  const LocalItemFacts({required this.items, required this.bytes});

  final int items;
  final int bytes;
}

class LocalSyncFacts {
  const LocalSyncFacts({
    required this.prayer,
    required this.settings,
    this.positionLabel,
  });

  final LocalItemFacts prayer;
  final LocalItemFacts settings;

  /// E.g. `JHN 3:16`, or null when nothing has been read yet.
  final String? positionLabel;
}

/// What this device holds for the prayer list, settings and reading position
/// (notes are counted from the database instead).
final localSyncFactsProvider = Provider.autoDispose<LocalSyncFacts>((ref) {
  // Re-read after each sync, which may have changed any of them.
  ref.watch(syncControllerProvider.select((s) => s.lastSyncedAt));
  final prefs = ref.read(sharedPreferencesProvider);

  var prayerItems = 0;
  var prayerBytes = 0;
  for (final item in ref.read(prayerListRepositoryProvider).readAll()) {
    if (item.deleted) continue;
    prayerItems++;
    prayerBytes += utf8.encode(item.toJsonString()).length;
  }

  var settingItems = 0;
  var settingBytes = 0;
  for (final key in syncedSettingKeys) {
    final value = prefs.get(key);
    if (value == null) continue;
    settingItems++;
    settingBytes += utf8.encode('$key${jsonEncode(value)}').length;
  }

  final book = prefs.getString(ReaderPositionKeys.book);
  final chapter = prefs.getInt(ReaderPositionKeys.chapter);
  final verse = prefs.getInt(ReaderPositionKeys.verse);
  final label = book != null && chapter != null
      ? '$book $chapter${verse == null ? '' : ':$verse'}'
      : null;

  return LocalSyncFacts(
    prayer: LocalItemFacts(items: prayerItems, bytes: prayerBytes),
    settings: LocalItemFacts(items: settingItems, bytes: settingBytes),
    positionLabel: label,
  );
});
