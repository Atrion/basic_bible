import 'dart:convert';

import 'package:basic_bible/src/features/sync/data/extras_merge.dart';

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
String encodePrayerBackup(List<PrayerRecord> items, {DateTime? now}) {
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
List<PrayerRecord> parsePrayerBackup(String content, {DateTime? now}) {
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
    if (rawItems is! List) throw const FormatException('Not a prayer list file.');
    return [
      for (final raw in rawItems)
        if (PrayerRecord.tryFromJson(raw) case final record?)
          if (!record.deleted) record,
    ];
  }

  // Plain text: one name per line. Fresh ids; the importer skips names that
  // are already on the list.
  final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final records = <PrayerRecord>[];
  var i = 0;
  for (final line in const LineSplitter().convert(trimmed)) {
    final name = line.trim();
    if (name.isEmpty) continue;
    records.add(
      PrayerRecord(
        id: 'import-$stamp-${i++}',
        text: name,
        createdAt: stamp + i,
        updatedAt: stamp + i,
        deleted: false,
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
({List<PrayerRecord> all, int applied}) mergePrayerImport({
  required List<PrayerRecord> current,
  required List<PrayerRecord> imported,
  required int now,
}) {
  final byId = {for (final r in current) r.id: r};
  final visibleTexts = {
    for (final r in current)
      if (!r.deleted) r.text.trim().toLowerCase(),
  };
  var applied = 0;
  for (final entry in imported) {
    final existing = byId[entry.id];
    if (existing == null) {
      final key = entry.text.trim().toLowerCase();
      if (visibleTexts.contains(key)) continue;
      visibleTexts.add(key);
      byId[entry.id] = entry.copyWith(text: entry.text.trim());
      applied++;
    } else if (existing.deleted) {
      byId[entry.id] = existing.copyWith(
        text: entry.text.trim(),
        deleted: false,
        updatedAt: now,
      );
      applied++;
    } else if (entry.updatedAt > existing.updatedAt &&
        entry.text.trim() != existing.text) {
      byId[entry.id] = existing.copyWith(
        text: entry.text.trim(),
        updatedAt: entry.updatedAt,
      );
      applied++;
    }
  }
  return (all: byId.values.toList(), applied: applied);
}
