import 'package:basic_bible/src/app_info.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Tab indexes inside the home shell (same order as the bottom bar):
/// Bible (0, the main tab), [Hymns,] Settings, Extras.
const int bibleTabIndex = 0;
const int hymnsTabIndex = 1; // only when kShowHymnsTab
const int settingsTabIndex = kShowHymnsTab ? 2 : 1;
const int extrasTabIndex = kShowHymnsTab ? 3 : 2;

/// Names used by code merged from the original project. There is no Home tab:
/// the Bible is the main tab.
abstract final class HomeTabs {
  static const home = bibleTabIndex;
  static const bible = bibleTabIndex;
  static const hymns = hymnsTabIndex;
  static const menu = extrasTabIndex;
}

/// The app always starts on the Bible tab.
final startupHomeTabIndexProvider = Provider<int>((ref) => bibleTabIndex);

/// ViewModel for the selected tab inside the authenticated home shell.
/// Always starts on the Bible tab.
final homeTabIndexProvider = StateProvider<int>((ref) => bibleTabIndex);
