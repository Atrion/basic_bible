import 'dart:convert';

import 'package:basic_bible/src/features/sync/data/extras_merge.dart';
import 'package:basic_bible/src/features/sync/data/extras_sync_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How much of one synced kind is stored on this device.
class LocalItemFacts {
  const LocalItemFacts({required this.items, required this.bytes});

  final int items;
  final int bytes;
}

/// What this device holds for the synced extras (notes are counted from the
/// database instead).
class LocalSyncFacts {
  const LocalSyncFacts({
    required this.prayer,
    required this.settings,
    required this.position,
    this.positionLabel,
  });

  final LocalItemFacts prayer;
  final LocalItemFacts settings;
  final LocalItemFacts position;

  /// E.g. `JHN 3:16`, or null when nothing has been read yet.
  final String? positionLabel;
}

LocalSyncFacts readLocalSyncFacts(SharedPreferences prefs) {
  var prayerItems = 0;
  var prayerBytes = 0;
  for (final raw
      in prefs.getStringList(ExtrasSyncRepository.prayerListKey) ??
          const <String>[]) {
    final record = PrayerRecord.tryParse(raw);
    if (record == null || record.deleted) continue;
    prayerItems++;
    prayerBytes += utf8.encode(raw).length;
  }

  var settingItems = 0;
  var settingBytes = 0;
  for (final key in kSyncedSettingKeys) {
    final value = prefs.get(key);
    if (value == null) continue;
    settingItems++;
    settingBytes += utf8.encode('$key${jsonEncode(value)}').length;
  }

  final book = prefs.getString('bible_book');
  final chapter = prefs.getInt('bible_chapter');
  final verse = prefs.getInt('bible_verse');
  final hasPosition = book != null && chapter != null;
  final label = hasPosition
      ? '$book $chapter${verse == null ? '' : ':$verse'}'
      : null;

  return LocalSyncFacts(
    prayer: LocalItemFacts(items: prayerItems, bytes: prayerBytes),
    settings: LocalItemFacts(items: settingItems, bytes: settingBytes),
    position: LocalItemFacts(
      items: hasPosition ? 1 : 0,
      bytes: label == null ? 0 : utf8.encode(label).length,
    ),
    positionLabel: label,
  );
}
