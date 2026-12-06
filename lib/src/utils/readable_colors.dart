import 'package:flutter/material.dart';

/// Accent colour for text, icons and outlines that must stay readable.
///
/// The Black and White themes set `primary` to the page background on
/// purpose (for buttons and bars), so text drawn in `primary` disappears
/// there. `readablePrimary` gives `primary` when it stands out from the page,
/// and the normal text colour when it doesn't.
extension ReadableColors on ColorScheme {
  Color get readablePrimary =>
      _contrast(primary, surface) >= 3 ? primary : onSurface;
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
