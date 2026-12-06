import 'package:basic_bible/src/app_info.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Tab indexes inside the home shell (same order as the bottom bar):
/// Home, Bible, [Hymns,] Settings, Extras.
const int homeTabIndex = 0;
const int bibleTabIndex = 1;
const int hymnsTabIndex = 2; // only when kShowHymnsTab
const int settingsTabIndex = kShowHymnsTab ? 3 : 2;
const int extrasTabIndex = kShowHymnsTab ? 4 : 3;

/// Names used by code merged from the original project (and by the Home
/// tab's shortcuts). Use these instead of bare numbers so adding a tab can't
/// silently send links to the wrong one.
abstract final class HomeTabs {
  static const home = homeTabIndex;
  static const bible = bibleTabIndex;
  static const hymns = hymnsTabIndex;
  static const settings = settingsTabIndex;
  static const menu = extrasTabIndex;
}

/// The app starts on the Home tab.
final startupHomeTabIndexProvider = Provider<int>((ref) => homeTabIndex);

/// ViewModel for the selected tab inside the authenticated home shell.
/// Always starts on the Home tab.
final homeTabIndexProvider = StateProvider<int>((ref) => homeTabIndex);
