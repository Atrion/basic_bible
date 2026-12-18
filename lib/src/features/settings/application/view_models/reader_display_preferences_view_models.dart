import 'package:basic_bible/src/services/shared_preferences_provider.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

final boldDivineNameProvider =
    StateNotifierProvider<BoldDivineNameNotifier, bool>((ref) {
      return BoldDivineNameNotifier(ref.read(sharedPreferencesProvider));
    });

/// Words of Jesus are always red; bold on top is optional and off by default,
/// matching the red-letter convention of print Bibles and most apps.
final boldWordsOfJesusProvider =
    StateNotifierProvider<BoldWordsOfJesusNotifier, bool>((ref) {
      return BoldWordsOfJesusNotifier(ref.read(sharedPreferencesProvider));
    });

final underlineProperNamesProvider =
    StateNotifierProvider<UnderlineProperNamesNotifier, bool>((ref) {
      return UnderlineProperNamesNotifier(ref.read(sharedPreferencesProvider));
    });

final underlineWordMetadataProvider =
    StateNotifierProvider<UnderlineWordMetadataNotifier, bool>((ref) {
      return UnderlineWordMetadataNotifier(ref.read(sharedPreferencesProvider));
    });

/// Whether a Strong's entry opened from a verse shows how the word is parsed
/// there (tense, case, stem and so on).
final strongsMorphologyProvider =
    StateNotifierProvider<StrongsMorphologyNotifier, bool>((ref) {
      return StrongsMorphologyNotifier(ref.read(sharedPreferencesProvider));
    });

/// Whether a Strong's entry opened from a verse also shows how other Greek
/// editions read the word, or the written (Ketiv) form of a Hebrew Qere.
final strongsVariantsProvider =
    StateNotifierProvider<StrongsVariantsNotifier, bool>((ref) {
      return StrongsVariantsNotifier(ref.read(sharedPreferencesProvider));
    });

/// Whether a Strong's entry for a person or place shows who or where it is.
final strongsNamesProvider = StateNotifierProvider<StrongsNamesNotifier, bool>((
  ref,
) {
  return StrongsNamesNotifier(ref.read(sharedPreferencesProvider));
});

final bracketTranslatorAdditionsProvider =
    StateNotifierProvider<BracketTranslatorAdditionsNotifier, bool>((ref) {
      return BracketTranslatorAdditionsNotifier(
        ref.read(sharedPreferencesProvider),
      );
    });

final useSourceBoldStylingProvider =
    StateNotifierProvider<UseSourceBoldStylingNotifier, bool>((ref) {
      return UseSourceBoldStylingNotifier(ref.read(sharedPreferencesProvider));
    });

final showSourceDetailsProvider =
    StateNotifierProvider<ShowSourceDetailsNotifier, bool>((ref) {
      return ShowSourceDetailsNotifier(ref.read(sharedPreferencesProvider));
    });

abstract class _ReaderDisplayPreferenceNotifier extends StateNotifier<bool> {
  _ReaderDisplayPreferenceNotifier(
    this._prefs,
    this._prefKey,
    bool defaultValue,
  ) : super(_prefs.getBool(_prefKey) ?? defaultValue);

  final SharedPreferences _prefs;
  final String _prefKey;

  Future<void> setEnabled(bool enabled) async {
    final previousState = state;
    state = enabled;

    try {
      final didPersist = await _prefs.setBool(_prefKey, enabled);
      if (!didPersist && state == enabled) {
        state = previousState;
      }
    } catch (_) {
      if (state == enabled) {
        state = previousState;
      }
      rethrow;
    }
  }
}

class BoldDivineNameNotifier extends _ReaderDisplayPreferenceNotifier {
  BoldDivineNameNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_bold_divine_name', true);
}

class BoldWordsOfJesusNotifier extends _ReaderDisplayPreferenceNotifier {
  BoldWordsOfJesusNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_bold_words_of_jesus', false);
}

class UnderlineProperNamesNotifier extends _ReaderDisplayPreferenceNotifier {
  UnderlineProperNamesNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_underline_proper_names', true);
}

class UnderlineWordMetadataNotifier extends _ReaderDisplayPreferenceNotifier {
  UnderlineWordMetadataNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_underline_word_metadata', false);
}

class StrongsMorphologyNotifier extends _ReaderDisplayPreferenceNotifier {
  StrongsMorphologyNotifier(SharedPreferences prefs)
    : super(prefs, 'strongs_show_morphology', false);
}

class StrongsVariantsNotifier extends _ReaderDisplayPreferenceNotifier {
  StrongsVariantsNotifier(SharedPreferences prefs)
    : super(prefs, 'strongs_show_variants', false);
}

class StrongsNamesNotifier extends _ReaderDisplayPreferenceNotifier {
  StrongsNamesNotifier(SharedPreferences prefs)
    : super(prefs, 'strongs_show_names', false);
}

class BracketTranslatorAdditionsNotifier
    extends _ReaderDisplayPreferenceNotifier {
  BracketTranslatorAdditionsNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_bracket_translator_additions', false);
}

class UseSourceBoldStylingNotifier extends _ReaderDisplayPreferenceNotifier {
  UseSourceBoldStylingNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_use_source_bold_styling', true);
}

class ShowSourceDetailsNotifier extends _ReaderDisplayPreferenceNotifier {
  ShowSourceDetailsNotifier(SharedPreferences prefs)
    : super(prefs, 'reader_show_source_details', false);
}
