import 'package:basic_bible/src/features/sync/data/drive_extras_api.dart';
import 'package:basic_bible/src/features/sync/data/sync_usage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('files are sorted into categories', () {
    expect(categoryOfFileName('settings.sync'), SyncCategory.settings);
    expect(categoryOfFileName('position.sync'), SyncCategory.position);
    expect(categoryOfFileName('prayer-1-0.sync'), SyncCategory.prayer);
    expect(categoryOfFileName('abc.json'), SyncCategory.notes);
    expect(categoryOfFileName('mystery.bin'), isNull);
  });

  test('usage adds up per category, tombstones counted separately', () {
    final report = categorizeUsage(const [
      DriveFileUsage(name: 'a.json', sizeBytes: 100),
      DriveFileUsage(name: 'b.json', sizeBytes: 50, isDeleted: true),
      DriveFileUsage(name: 'prayer-1.sync', sizeBytes: 10),
      DriveFileUsage(name: 'other.bin', sizeBytes: 5),
    ]);
    expect(report.of(SyncCategory.notes).files, 2);
    expect(report.of(SyncCategory.notes).bytes, 150);
    expect(report.of(SyncCategory.notes).liveFiles, 1);
    expect(report.of(SyncCategory.prayer).bytes, 10);
    expect(report.of(SyncCategory.settings).files, 0);
    expect(report.otherBytes, 5);
    expect(report.totalBytes, 165);
  });

  test('formatBytes', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1023), '1023 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(10 * 1024), '10 KB');
    expect(formatBytes(5 * 1024 * 1024), '5.0 MB');
  });
}
