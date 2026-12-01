import 'package:basic_bible/src/features/prayer/data/prayer_backup.dart';
import 'package:basic_bible/src/features/sync/data/extras_merge.dart';
import 'package:flutter_test/flutter_test.dart';

PrayerRecord rec(
  String id,
  String text, {
  int updatedAt = 100,
  bool deleted = false,
}) => PrayerRecord(
  id: id,
  text: text,
  createdAt: 1,
  updatedAt: updatedAt,
  deleted: deleted,
);

void main() {
  group('file formats', () {
    test('export then parse gives the same entries, without removed ones', () {
      final json = encodePrayerBackup([
        rec('a', 'Mary'),
        rec('b', 'John', deleted: true),
        rec('c', 'Safe travel'),
      ]);
      final parsed = parsePrayerBackup(json);
      expect(parsed.map((r) => r.id).toList(), ['a', 'c']);
      expect(parsed.first.text, 'Mary');
    });

    test('a text file gives one entry per non-blank line', () {
      final parsed = parsePrayerBackup(
        '﻿Mary\n\n  John  \r\nSafe travel\n',
      );
      expect(parsed.map((r) => r.text).toList(), [
        'Mary',
        'John',
        'Safe travel',
      ]);
      expect(parsed.map((r) => r.id).toSet().length, 3);
    });

    test('files that are not prayer lists are rejected', () {
      expect(() => parsePrayerBackup(''), throwsFormatException);
      expect(
        () => parsePrayerBackup('{"type":"notes"}'),
        throwsFormatException,
      );
      expect(() => parsePrayerBackup('{broken'), throwsFormatException);
    });
  });

  group('mergePrayerImport', () {
    test('adds new entries and skips ones already there by text', () {
      final result = mergePrayerImport(
        current: [rec('a', 'Mary')],
        imported: [rec('x', 'mary '), rec('y', 'John')],
        now: 500,
      );
      expect(result.applied, 1);
      expect(
        result.all.where((r) => !r.deleted).map((r) => r.text).toSet(),
        {'Mary', 'John'},
      );
    });

    test('importing the same file twice changes nothing the second time', () {
      final file = [rec('a', 'Mary'), rec('b', 'John')];
      final first = mergePrayerImport(current: [], imported: file, now: 1);
      final second = mergePrayerImport(
        current: first.all,
        imported: file,
        now: 2,
      );
      expect(first.applied, 2);
      expect(second.applied, 0);
    });

    test('an entry removed here comes back when imported', () {
      final result = mergePrayerImport(
        current: [rec('a', 'Mary', deleted: true, updatedAt: 900)],
        imported: [rec('a', 'Mary')],
        now: 1000,
      );
      expect(result.applied, 1);
      final back = result.all.single;
      expect(back.deleted, isFalse);
      expect(back.updatedAt, 1000); // newer than the removal, so it syncs
    });

    test('a newer edit in the file wins; an older one does not', () {
      final newer = mergePrayerImport(
        current: [rec('a', 'Mary', updatedAt: 100)],
        imported: [rec('a', 'Mary Jane', updatedAt: 200)],
        now: 300,
      );
      expect(newer.all.single.text, 'Mary Jane');
      final older = mergePrayerImport(
        current: [rec('a', 'Mary Jane', updatedAt: 200)],
        imported: [rec('a', 'Mary', updatedAt: 100)],
        now: 300,
      );
      expect(older.applied, 0);
      expect(older.all.single.text, 'Mary Jane');
    });
  });
}
