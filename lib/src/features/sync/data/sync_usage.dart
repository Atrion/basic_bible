import 'package:basic_bible/src/features/sync/data/drive_extras_api.dart';

/// The kinds of data that can be synced, as shown on the Sync & Backup page.
enum SyncCategory { notes, prayer, settings, position }

/// Which category a file in the Drive app-data folder belongs to, or null for
/// a file this app does not recognise.
SyncCategory? categoryOfFileName(String name) {
  if (name == 'settings$kExtraFileSuffix') return SyncCategory.settings;
  if (name == 'position$kExtraFileSuffix') return SyncCategory.position;
  if (name.startsWith('prayer-') && name.endsWith(kExtraFileSuffix)) {
    return SyncCategory.prayer;
  }
  if (name.endsWith('.json')) return SyncCategory.notes;
  return null;
}

class CategoryUsage {
  const CategoryUsage({
    this.files = 0,
    this.bytes = 0,
    this.deletedFiles = 0,
  });

  /// Files in Drive for this category (tombstones included).
  final int files;
  final int bytes;

  /// How many of [files] are deletion markers.
  final int deletedFiles;

  int get liveFiles => files - deletedFiles;
}

/// What the app keeps in the user's hidden Drive folder, per category.
class SyncUsageReport {
  const SyncUsageReport(this._byCategory, this.otherBytes);

  final Map<SyncCategory, CategoryUsage> _byCategory;

  /// Bytes in files this app version does not recognise (counted in the total).
  final int otherBytes;

  CategoryUsage of(SyncCategory category) =>
      _byCategory[category] ?? const CategoryUsage();

  int get totalBytes =>
      otherBytes + _byCategory.values.fold(0, (sum, c) => sum + c.bytes);
}

SyncUsageReport categorizeUsage(List<DriveFileUsage> files) {
  final files0 = <SyncCategory, int>{};
  final bytes = <SyncCategory, int>{};
  final deleted = <SyncCategory, int>{};
  var other = 0;
  for (final file in files) {
    final category = categoryOfFileName(file.name);
    if (category == null) {
      other += file.sizeBytes;
      continue;
    }
    files0[category] = (files0[category] ?? 0) + 1;
    bytes[category] = (bytes[category] ?? 0) + file.sizeBytes;
    if (file.isDeleted) deleted[category] = (deleted[category] ?? 0) + 1;
  }
  return SyncUsageReport({
    for (final c in files0.keys)
      c: CategoryUsage(
        files: files0[c]!,
        bytes: bytes[c] ?? 0,
        deletedFiles: deleted[c] ?? 0,
      ),
  }, other);
}

/// "1.2 KB", "3 MB" (binary units, one decimal under 10).
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var value = bytes / 1024;
  var i = 0;
  while (value >= 1024 && i < units.length - 1) {
    value /= 1024;
    i++;
  }
  final text = value < 10 ? value.toStringAsFixed(1) : value.round().toString();
  return '$text ${units[i]}';
}
