import 'dart:async';

import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A word of verse text that carries Strong's numbers. It is an ordinary
/// [TextSpan]; the numbers ride along so a tap on the text can tell which word
/// was hit (see [PendingStrongsTap]). [ids] is empty for untagged text.
class StrongsTextSpan extends TextSpan {
  const StrongsTextSpan({
    required this.ids,
    super.text,
    super.style,
    super.recognizer,
    super.mouseCursor,
  });

  final List<StrongsId> ids;
}

/// The Strong's word under the pointer that is currently going down, for the
/// verse tap that follows it.
///
/// Verse text handles taps per verse (one accessibility node per verse, not
/// per word), so the word cannot have its own handler. Instead the text notes
/// the word at pointer-down, and the verse's tap handler [take]s it, which is
/// how a tap on a word can open its entry while a tap elsewhere in the verse
/// still selects the verse. Cleared right after the pointer comes up, once
/// the tap has been delivered, so a stale word never leaks into a later tap.
class PendingStrongsTap {
  List<StrongsId>? _ids;

  void note(List<StrongsId>? ids) =>
      _ids = ids == null || ids.isEmpty ? null : ids;

  /// Returns the noted word's numbers and forgets them.
  List<StrongsId>? take() {
    final ids = _ids;
    _ids = null;
    return ids;
  }

  /// Forgets the noted word once the current event has been handled (the tap
  /// is delivered while the pointer-up event is still being dispatched).
  void clearSoon() => scheduleMicrotask(() => _ids = null);

  /// Notes the word at [globalPosition] in the text rendered by [textContext]
  /// (a context whose nearest render object is the paragraph), or none.
  void noteAt(BuildContext? textContext, Offset globalPosition) {
    final box = textContext?.findRenderObject();
    if (box is! RenderParagraph || !box.hasSize) {
      note(null);
      return;
    }
    final offset = box.getPositionForOffset(box.globalToLocal(globalPosition));
    final span = box.text.getSpanForPosition(offset);
    note(span is StrongsTextSpan ? span.ids : null);
  }
}

/// The one shared instance: only one pointer taps at a time.
final PendingStrongsTap pendingStrongsTap = PendingStrongsTap();
