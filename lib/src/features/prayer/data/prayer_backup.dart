import 'dart:convert';

import 'package:basic_bible/src/features/prayer/models/prayer_item.dart';

/// Reading and writing the prayer list as a file (no Flutter or I/O here, so
/// it can be unit-tested).
///
/// Two formats can be imported:
///  * the JSON file this app exports (`type: "prayer-list"`), which keeps each
///    entry's id so importing it twice never makes duplicates, and
///  * a plain text file with one name per line.
const String kPrayerBackupType = 'prayer-list';
const int kPrayerBackupVersion = 1;

/// The JSON file for [items] (removed entries are not exported).
String encodePrayerBackup(List<PrayerItem> items, {DateTime? now}) {
  const encoder = JsonEncoder.withIndent('  ');
  return encoder.convert({
    'type': kPrayerBackupType,
    'version': kPrayerBackupVersion,
    'app': 'From Gravel Hill Bible',
    'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'items': [
      for (final item in items)
        if (!item.deleted) item.toJson(),
    ],
  });
}

/// Entries found in an imported file. Throws [FormatException] when the file
/// is neither format.
List<PrayerItem> parsePrayerBackup(String content, {DateTime? now}) {
  final text = content.startsWith('﻿') ? content.substring(1) : content;
  final trimmed = text.trim();
  if (trimmed.isEmpty) throw const FormatException('The file is empty.');

  if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      throw const FormatException('Not a prayer list file.');
    }
    final rawItems = decoded is Map
        ? (decoded['type'] == kPrayerBackupType ? decoded['items'] : null)
        : decoded;
    if (rawItems is! List)
      throw const FormatException('Not a prayer list file.');
    return [
      for (final raw in rawItems)
        if (PrayerItem.tryFromJson(raw) case final record?)
          if (!record.deleted) record,
    ];
  }

  // Plain text: one name per line. Fresh ids; the importer skips names that
  // are already on the list.
  final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final records = <PrayerItem>[];
  var i = 0;
  for (final line in const LineSplitter().convert(trimmed)) {
    final name = line.trim();
    if (name.isEmpty) continue;
    records.add(
      PrayerItem(
        id: 'import-$stamp-${i++}',
        title: name,
        createdAt: stamp + i,
        updatedAt: stamp + i,
      ),
    );
  }
  return records;
}

class PrayerImportResult {
  const PrayerImportResult({required this.total, required this.applied});

  /// Entries in the file.
  final int total;

  /// Entries that changed the list (new, brought back, or newer than ours).
  final int applied;
}

/// Works out the new full list when [imported] entries are brought in. Pure
/// so it can be tested; [PrayerListNotifier.importItems] stores the result.
///
/// Per entry (matched by id): new -> added; removed here -> brought back (you
/// chose to import it); present here -> the newer edit wins. An entry with no
/// matching id is skipped when the same text is already on the list.
({List<PrayerItem> all, int applied}) mergePrayerImport({
  required List<PrayerItem> current,
  required List<PrayerItem> imported,
  required int now,
}) {
  final byId = {for (final r in current) r.id: r};
  final visibleTexts = {
    for (final r in current)
      if (!r.deleted) r.title.trim().toLowerCase(),
  };
  var applied = 0;
  for (final entry in imported) {
    final existing = byId[entry.id];
    final title = entry.title.trim();
    if (existing == null) {
      if (visibleTexts.contains(title.toLowerCase())) continue;
      visibleTexts.add(title.toLowerCase());
      byId[entry.id] = entry;
      applied++;
    } else if (existing.deleted) {
      // Brought back on purpose; stamped now so it wins over the removal.
      byId[entry.id] = entry.copyWith(deleted: false, updatedAt: now);
      applied++;
    } else if (entry.updatedAt > existing.updatedAt && entry != existing) {
      byId[entry.id] = entry;
      applied++;
    }
  }
  return (all: byId.values.toList(), applied: applied);
}
