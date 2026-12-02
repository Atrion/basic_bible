import 'dart:convert';

import 'package:basic_bible/src/features/sync/data/drive_app_data_file_api.dart';
import 'package:basic_bible/src/features/sync/models/sync_choices.dart';
import 'package:http/http.dart' as http;

/// One file in the Drive app-data folder, as listed for the storage view.
class DriveFileUsage {
  const DriveFileUsage({
    required this.name,
    required this.sizeBytes,
    this.isDeleted = false,
  });

  final String name;
  final int sizeBytes;

  /// A deletion marker (notes keep these so a deletion reaches other devices).
  final bool isDeleted;
}

/// Which kind of data a file in the Drive app-data folder belongs to, or null
/// for a file this app does not recognise.
SyncDataType? dataTypeOfFileName(String name) {
  if (name == AppDataFiles.prayerList) return SyncDataType.prayerList;
  if (name == AppDataFiles.settings) return SyncDataType.settings;
  if (name == AppDataFiles.readingPosition) return SyncDataType.readingPosition;
  if (name == AppDataFiles.hymnFavorites) return SyncDataType.hymnFavorites;
  if (name == AppDataFiles.hymnLibrary) return SyncDataType.hymnBooks;
  if (name.startsWith(AppDataFiles.importedHymnalPrefix)) {
    return SyncDataType.importedHymnBooks;
  }
  if (name.endsWith('.json')) return SyncDataType.notes;
  return null;
}

class TypeUsage {
  const TypeUsage({this.files = 0, this.bytes = 0, this.deletedFiles = 0});

  /// Files in Drive for this kind (deletion markers included).
  final int files;
  final int bytes;

  /// How many of [files] are deletion markers.
  final int deletedFiles;

  int get liveFiles => files - deletedFiles;
}

/// What the app keeps in the user's hidden Drive folder, per kind of data.
class SyncUsageReport {
  const SyncUsageReport(this._byType, this.otherBytes);

  final Map<SyncDataType, TypeUsage> _byType;

  /// Bytes in files this app version does not recognise (counted in the total).
  final int otherBytes;

  TypeUsage of(SyncDataType type) => _byType[type] ?? const TypeUsage();

  int get totalBytes =>
      otherBytes + _byType.values.fold(0, (sum, usage) => sum + usage.bytes);
}

SyncUsageReport categorizeUsage(List<DriveFileUsage> files) {
  final count = <SyncDataType, int>{};
  final bytes = <SyncDataType, int>{};
  final deleted = <SyncDataType, int>{};
  var other = 0;
  for (final file in files) {
    final type = dataTypeOfFileName(file.name);
    if (type == null) {
      other += file.sizeBytes;
      continue;
    }
    count[type] = (count[type] ?? 0) + 1;
    bytes[type] = (bytes[type] ?? 0) + file.sizeBytes;
    if (file.isDeleted) deleted[type] = (deleted[type] ?? 0) + 1;
  }
  return SyncUsageReport({
    for (final type in count.keys)
      type: TypeUsage(
        files: count[type]!,
        bytes: bytes[type] ?? 0,
        deletedFiles: deleted[type] ?? 0,
      ),
  }, other);
}

/// Lists the names and sizes of the app-data files (one read-only request per
/// 1000 files). Used only by the Sync & Backup page.
class GoogleDriveUsageApi {
  GoogleDriveUsageApi(this._client);

  final http.Client _client;

  Future<List<DriveFileUsage>> list(String accessToken) async {
    final usage = <DriveFileUsage>[];
    String? pageToken;
    do {
      final response = await _client.get(
        Uri.https('www.googleapis.com', '/drive/v3/files', {
          'spaces': 'appDataFolder',
          'fields': 'nextPageToken,files(name,size,appProperties)',
          'pageSize': '1000',
          if (pageToken != null) 'pageToken': pageToken,
        }),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      if (response.statusCode != 200) {
        throw Exception(
          'Google Drive usage listing failed (HTTP ${response.statusCode})',
        );
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      for (final raw in (json['files'] as List<dynamic>? ?? const [])) {
        final file = raw as Map<String, dynamic>;
        final props = file['appProperties'] as Map<String, dynamic>?;
        usage.add(
          DriveFileUsage(
            name: file['name'] as String? ?? '',
            sizeBytes: int.tryParse('${file['size'] ?? ''}') ?? 0,
            isDeleted: props?['deleted'] == '1',
          ),
        );
      }
      pageToken = json['nextPageToken'] as String?;
    } while (pageToken != null);
    return usage;
  }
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
