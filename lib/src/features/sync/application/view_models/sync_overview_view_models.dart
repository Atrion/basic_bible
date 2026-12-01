import 'package:basic_bible/src/features/sync/application/view_models/sync_view_models.dart';
import 'package:basic_bible/src/features/sync/data/extras_sync_repository.dart';
import 'package:basic_bible/src/features/sync/data/local_sync_facts.dart';
import 'package:basic_bible/src/features/sync/data/sync_usage.dart';
import 'package:basic_bible/src/services/app_database.dart';
import 'package:basic_bible/src/services/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The per-category "sync this" switch. Stored on this device only, default on.
class SyncCategoryEnabledNotifier extends StateNotifier<bool> {
  SyncCategoryEnabledNotifier(this._prefs, this._key)
    : super(_prefs.getBool(_key) ?? true);

  final SharedPreferences _prefs;
  final String _key;

  Future<void> setEnabled(bool value) async {
    state = value;
    await _prefs.setBool(_key, value);
  }

  /// Re-read after the repository changed the switch (cloud copy deleted).
  void reload() => state = _prefs.getBool(_key) ?? true;
}

StateNotifierProvider<SyncCategoryEnabledNotifier, bool> _enabledProvider(
  SyncCategory category,
) => StateNotifierProvider<SyncCategoryEnabledNotifier, bool>(
  (ref) => SyncCategoryEnabledNotifier(
    ref.read(sharedPreferencesProvider),
    ExtrasSyncRepository.enabledKeyOf(category),
  ),
);

final syncNotesEnabledProvider = _enabledProvider(SyncCategory.notes);
final syncPrayerEnabledProvider = _enabledProvider(SyncCategory.prayer);
final syncSettingsEnabledProvider = _enabledProvider(SyncCategory.settings);
final syncPositionEnabledProvider = _enabledProvider(SyncCategory.position);

/// What is in the user's Drive, per category. Null when not signed in.
/// Refreshes after every sync.
final syncUsageProvider = FutureProvider.autoDispose<SyncUsageReport?>((
  ref,
) async {
  final sync = ref.watch(syncControllerProvider);
  if (!sync.isSignedIn || sync.isSyncing) return null;
  return ref.read(extrasSyncRepositoryProvider).fetchUsage();
});

final annotationStorageSummaryProvider =
    FutureProvider.autoDispose<AnnotationStorageSummary>((ref) {
      ref.watch(syncControllerProvider.select((s) => s.lastSyncedAt));
      return ref.read(appDatabaseProvider).getAnnotationStorageSummary();
    });

/// What this device holds for prayer list, settings and reading position.
final localSyncFactsProvider = Provider.autoDispose<LocalSyncFacts>((ref) {
  // Re-read after each sync, which may have changed any of them.
  ref.watch(syncControllerProvider.select((s) => s.lastSyncedAt));
  return readLocalSyncFacts(ref.read(sharedPreferencesProvider));
});
