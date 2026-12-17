import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/features/strongs/application/lsj_providers.dart';
import 'package:basic_bible/src/features/strongs/models/lsj_markup.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The full LSJ entry for a Greek number, as an expandable section. The
/// lexicon is only read from the bundled file once the section is opened.
/// Hebrew shows nothing.
class LsjSection extends ConsumerStatefulWidget {
  const LsjSection({super.key, required this.id});

  final StrongsId id;

  @override
  ConsumerState<LsjSection> createState() => _LsjSectionState();
}

class _LsjSectionState extends ConsumerState<LsjSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (widget.id.isHebrew) return const SizedBox.shrink();
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.labelLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    );
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      title: Text(t.lsjTitle, style: titleStyle),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      onExpansionChanged: (open) => setState(() => _open = open),
      children: [
        if (_open) ...[
          ref
              .watch(lsjEntryProvider(widget.id))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(8),
                  child: LinearProgressIndicator(),
                ),
                error: (_, _) => Text(t.lsjNoEntry),
                data: (markup) => markup == null
                    ? Text(t.lsjNoEntry)
                    : LsjEntryView(markup: markup),
              ),
          const SizedBox(height: 8),
          Text(t.lsjCredit, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// Draws a parsed LSJ entry: indented paragraphs, bold and italic runs, and
/// tappable citation marks.
class LsjEntryView extends StatelessWidget {
  const LsjEntryView({super.key, required this.markup});

  final String markup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyMedium ?? const TextStyle();
    final paragraphs = parseLsjEntry(markup);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final paragraph in paragraphs)
          Padding(
            padding: EdgeInsets.only(left: 12.0 * paragraph.level, bottom: 6),
            child: SelectableText.rich(
              TextSpan(
                style: base,
                children: [
                  for (final run in paragraph.runs)
                    run.isCitation
                        ? WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: _Citation(run: run),
                          )
                        : TextSpan(
                            text: run.text,
                            style: TextStyle(
                              fontWeight: run.bold ? FontWeight.w700 : null,
                              fontStyle: run.italic ? FontStyle.italic : null,
                            ),
                          ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Citation extends StatelessWidget {
  const _Citation({required this.run});

  final LsjRun run;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = run.detail ?? '';
    return GestureDetector(
      onTap: detail.isEmpty
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: Text(AppLocalizations.of(dialogContext)!.lsjSources),
                content: SingleChildScrollView(child: SelectableText(detail)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(
                      MaterialLocalizations.of(dialogContext).okButtonLabel,
                    ),
                  ),
                ],
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Text(
          '[${run.text}]',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.primary,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}
