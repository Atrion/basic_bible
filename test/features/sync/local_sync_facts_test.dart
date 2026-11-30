import 'package:basic_bible/src/features/sync/data/extras_merge.dart';
import 'package:basic_bible/src/features/sync/data/local_sync_facts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('empty device', () async {
    SharedPreferences.setMockInitialValues({});
    final facts = readLocalSyncFacts(await SharedPreferences.getInstance());
    expect(facts.prayer.items, 0);
    expect(facts.settings.items, 0);
    expect(facts.position.items, 0);
    expect(facts.positionLabel, isNull);
  });

  test('counts prayers (not deleted ones), settings and position', () async {
    final live = PrayerRecord(
      id: 'a',
      text: 'Peace',
      createdAt: 1,
      updatedAt: 1,
      deleted: false,
    ).toJsonString();
    final gone = PrayerRecord(
      id: 'b',
      text: 'Old',
      createdAt: 1,
      updatedAt: 2,
      deleted: true,
    ).toJsonString();
    final someKey = kSyncedSettingKeys.first;
    SharedPreferences.setMockInitialValues({
      'prayer_list': [live, gone],
      'bible_book': 'JHN',
      'bible_chapter': 3,
      'bible_verse': 16,
      someKey: 'x',
    });
    final facts = readLocalSyncFacts(await SharedPreferences.getInstance());
    expect(facts.prayer.items, 1);
    expect(facts.prayer.bytes, greaterThan(0));
    expect(facts.settings.items, 1);
    expect(facts.positionLabel, 'JHN 3:16');
    expect(facts.position.items, 1);
  });
}
