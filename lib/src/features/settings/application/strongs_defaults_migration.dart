import 'package:shared_preferences/shared_preferences.dart';

/// The preference keys of the Strong's settings that are now off by default.
const kStrongsSettingKeys = [
  'reader_underline_word_metadata', // Highlight Strong's Words
  'strongs_show_morphology', // word parsing
  'strongs_show_variants', // other readings
  'strongs_show_names', // people and places
];

const _migratedKey = 'strongs_defaults_off_migrated';

/// Strong's features used to be on unless switched off. They are now off
/// unless switched on, but nobody who already has the app should lose them:
/// the first time this runs on an existing install, every Strong's setting
/// the reader never touched is saved as on, which is what they were seeing.
/// A fresh install has nothing saved yet, so it gets the new defaults.
Future<void> keepStrongsSettingsForExistingUsers(
  SharedPreferences prefs,
) async {
  if (prefs.containsKey(_migratedKey)) return;
  final isExistingInstall = prefs.getKeys().isNotEmpty;
  if (isExistingInstall) {
    for (final key in kStrongsSettingKeys) {
      if (prefs.getBool(key) == null) await prefs.setBool(key, true);
    }
  }
  await prefs.setBool(_migratedKey, true);
}
