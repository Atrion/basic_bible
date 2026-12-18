import 'package:basic_bible/src/features/settings/application/strongs_defaults_migration.dart';
import 'package:basic_bible/src/features/settings/application/view_models/reader_display_preferences_view_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  test('a fresh install gets every Strong\'s setting off', () async {
    final prefs = await _prefs({});
    await keepStrongsSettingsForExistingUsers(prefs);
    for (final key in kStrongsSettingKeys) {
      expect(prefs.getBool(key), isNull, reason: key);
    }
    expect(StrongsMorphologyNotifier(prefs).state, isFalse);
    expect(StrongsNamesNotifier(prefs).state, isFalse);
    expect(StrongsVariantsNotifier(prefs).state, isFalse);
    expect(UnderlineWordMetadataNotifier(prefs).state, isFalse);
  });

  test('an existing install keeps what it was seeing', () async {
    // Some unrelated setting proves the app has been used; the reader never
    // touched the Strong's ones, so they were on by default.
    final prefs = await _prefs({'reader_bold_divine_name': false});
    await keepStrongsSettingsForExistingUsers(prefs);
    expect(StrongsMorphologyNotifier(prefs).state, isTrue);
    expect(StrongsNamesNotifier(prefs).state, isTrue);
    expect(StrongsVariantsNotifier(prefs).state, isTrue);
    expect(UnderlineWordMetadataNotifier(prefs).state, isTrue);
  });

  test('a setting the reader switched off stays off', () async {
    final prefs = await _prefs({
      'strongs_show_names': false,
      'reader_underline_word_metadata': true,
    });
    await keepStrongsSettingsForExistingUsers(prefs);
    expect(StrongsNamesNotifier(prefs).state, isFalse);
    expect(UnderlineWordMetadataNotifier(prefs).state, isTrue);
    expect(StrongsMorphologyNotifier(prefs).state, isTrue);
  });

  test('runs once: later switching a setting off is not undone', () async {
    final prefs = await _prefs({'reader_bold_divine_name': true});
    await keepStrongsSettingsForExistingUsers(prefs);
    await prefs.setBool('strongs_show_names', false);
    await keepStrongsSettingsForExistingUsers(prefs);
    expect(prefs.getBool('strongs_show_names'), isFalse);
  });
}
