import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/features/strongs/application/strongs_meanings_providers.dart';
import 'package:basic_bible/src/features/strongs/application/strongs_providers.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:basic_bible/src/features/strongs/presentation/lsj_section.dart';
import 'package:basic_bible/src/features/strongs/presentation/strongs_concordance_screen.dart';
import 'package:basic_bible/src/features/settings/application/view_models/reader_display_preferences_view_models.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:basic_bible/src/utils/readable_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the dictionary entry for [id] in a bottom sheet. Safe to call from
/// anywhere a verse or word is shown; entries inside the sheet (`{H433}`)
/// open the same sheet for that entry.
///
/// With [verse], the entry also shows how the word is parsed in that verse.
Future<void> showStrongsSheet(
  BuildContext context,
  StrongsId id, {
  BibleReference? verse,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => StrongsSheet(id: id, verse: verse),
  );
}

class StrongsSheet extends ConsumerWidget {
  const StrongsSheet({super.key, required this.id, this.verse});

  final StrongsId id;

  /// The verse the entry was opened from, if any.
  final BibleReference? verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final entry = ref.watch(strongsLocalEntryProvider(id));

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: entry.when(
          loading: () => const SizedBox(
            height: 160,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(t.strongsNoEntry(id.key)),
          ),
          data: (entry) {
            if (entry == null) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(t.strongsNoEntry(id.key)),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Chip(
                      label: Text('${t.strongsLabel} ${id.key}'),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      id.isHebrew ? t.strongsHebrew : t.strongsGreek,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: id.isHebrew
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: SizedBox(
                    width: double.infinity,
                    child: SelectableText(
                      entry.word,
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: theme.colorScheme.readablePrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    entry.transliteration,
                    if (entry.pronunciation.isNotEmpty)
                      '(${entry.pronunciation})',
                  ].where((part) => part.isNotEmpty).join(' '),
                  style: theme.textTheme.titleMedium,
                ),
                if (entry.gloss != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '“${entry.gloss}”',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (entry.partOfSpeech != null)
                  Text(
                    entry.partOfSpeech!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (verse != null && ref.watch(strongsMorphologyProvider))
                  _InThisVerse(id: id, verse: verse!),
                if (entry.senses.isNotEmpty)
                  _Meanings(
                    title: t.strongsMeaningsTitle,
                    senses: entry.senses,
                  ),
                if (entry.definition != null)
                  _Section(
                    title: t.strongsDefinition,
                    text: entry.definition!,
                    onEntryTap: (other) => showStrongsSheet(context, other),
                  ),
                // Only for entries STEP marks as a proper name: the names data also
                // lists God's titles and places that contain "God" under H430.
                if (ref.watch(strongsNamesProvider) &&
                    (entry.partOfSpeech ?? '').contains('Proper Name'))
                  _NameDetails(id: id, morph: entry.partOfSpeech, verse: verse),
                if (entry.origin != null)
                  _Section(
                    title: t.strongsOrigin,
                    text: entry.origin!,
                    onEntryTap: (other) => showStrongsSheet(context, other),
                  ),
                if (entry.kjvUsage != null)
                  _Section(
                    title: t.strongsKjvUsage,
                    text: entry.kjvUsage!,
                    onEntryTap: (other) => showStrongsSheet(context, other),
                  ),
                if (entry.fullDefinition != null)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    title: Text(
                      t.strongsFullDefinition,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    expandedAlignment: Alignment.centerLeft,
                    children: [
                      SelectableText(
                        entry.fullDefinition!,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                LsjSection(id: id),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.manage_search),
                    label: Text(t.strongsFindVerses),
                    onPressed: () => openStrongsConcordance(context, id),
                  ),
                ),
                const SizedBox(height: 12),
                if (entry.meaningSource == StrongsMeaningSource.ubs) ...[
                  Text(
                    t.strongsUbsCredit,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                if (entry.meaningSource ==
                    StrongsMeaningSource.translatedGlosses) ...[
                  Text(
                    t.strongsGlossesTranslated,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  t.strongsStepCredit,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t.strongsLexiconCredit,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// How the word is parsed in the verse the entry was opened from. Shows
/// nothing while loading or when STEP Bible has no match, so the sheet never
/// waits on it.
class _InThisVerse extends ConsumerWidget {
  const _InThisVerse({required this.id, required this.verse});

  final StrongsId id;
  final BibleReference verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref
        .watch(strongsParsingProvider((verse: verse, id: id)))
        .asData
        ?.value;
    if (words == null || words.isEmpty) return const SizedBox.shrink();
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final showVariants = ref.watch(strongsVariantsProvider);
    final seen = <String>{};
    final rows = <Widget>[];
    for (final word in words) {
      if (!seen.add(
        '${word.form}|${word.parsing}|${word.gloss}|${word.editions}|${word.variants}',
      )) {
        continue;
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Directionality(
                textDirection: id.isHebrew
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Text(
                  word.form,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.readablePrimary,
                  ),
                ),
              ),
              if (word.transliteration.isNotEmpty)
                Text(
                  word.transliteration,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              if (word.parsing.isNotEmpty)
                Text(word.parsing, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      );
      final detail = <String>[
        if (word.gloss.isNotEmpty) '${t.strongsMeaningHere}: ${word.gloss}',
        if (word.isQere)
          t.strongsQere
        else if (!id.isHebrew)
          word.editions.isEmpty
              ? t.strongsEditionsAll
              : '${t.strongsEditionsSome}: ${word.editions.join(', ')}',
      ];
      if (showVariants && word.variants.isNotEmpty) {
        detail.add(
          '${word.isQere ? t.strongsKetiv : t.strongsOtherReadings}: '
          '${word.variants}',
        );
      }
      if (detail.isNotEmpty) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              detail.join('  ·  '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.strongsInThisVerse,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          ...rows,
        ],
      ),
    );
  }
}

/// Who or where a name is, from STEP Bible's proper-names data.
class _NameDetails extends ConsumerWidget {
  const _NameDetails({required this.id, required this.morph, this.verse});

  final StrongsId id;
  final String? morph;

  /// The verse the sheet was opened from, to pick the right person.
  final BibleReference? verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(strongsNamesForProvider(id)).asData?.value;
    if (all == null || all.isEmpty) return const SizedBox.shrink();
    // The names data is keyed by English verse numbers.
    final english = verse?.verse == null
        ? null
        : ref.watch(strongsEnglishVerseProvider(verse!)).asData?.value;
    final names = relevantStrongsNames(
      all,
      morph,
      verse: english?.verse == null
          ? null
          : '${english!.bookId.toUpperCase()}.${english.chapter}.${english.verse}',
    );
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    if (names.length > 1) {
      // One number, several people or places (every "Judas"): a line each,
      // without the family details, which belong to one person.
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.strongsNameDetails,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            for (final other in names)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: other.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text:
                            ': ${other.brief ?? other.description ?? other.summary ?? ''}',
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
        ),
      );
    }
    final name = names.first;
    final isPlace = (morph ?? '').toLowerCase().contains('location');
    // A place's entry gets the description only: the family on record is the
    // person the place is named for.
    final facts = isPlace
        ? const <(String, String?)>[]
        : <(String, String?)>[
            (t.strongsNameParents, name.parents),
            (t.strongsNameSiblings, name.siblings),
            (t.strongsNamePartners, name.partners),
            (t.strongsNameChildren, name.children),
            (t.strongsNameTribe, name.tribe),
          ];
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.strongsNameDetails,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name.summary ?? name.brief ?? name.description ?? name.name,
            style: theme.textTheme.bodyLarge,
          ),
          for (final (label, value) in facts)
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$label: ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: value),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
        ],
      ),
    );
  }
}

/// The word's meanings in the reader's language (UBS dictionaries): each a
/// gloss in bold, then its short definition.
class _Meanings extends StatelessWidget {
  const _Meanings({required this.title, required this.senses});

  final String title;
  final List<StrongsSense> senses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          for (final sense in senses)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: sense.gloss,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (sense.meaning != null)
                      TextSpan(text: ': ${sense.meaning}'),
                  ],
                ),
                style: theme.textTheme.bodyLarge,
              ),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.text,
    required this.onEntryTap,
  });

  final String title;
  final String text;
  final ValueChanged<StrongsId> onEntryTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(children: strongsTextSpans(context, text, onEntryTap)),
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

final RegExp _entryRef = RegExp(r'\{([HG]\d{1,4})\}');

/// [text] with each `{H433}` cross-reference turned into a tappable
/// "H433" that calls [onTap].
List<InlineSpan> strongsTextSpans(
  BuildContext context,
  String text,
  ValueChanged<StrongsId> onTap,
) {
  final color = Theme.of(context).colorScheme.readablePrimary;
  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in _entryRef.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final id = StrongsId.tryParse(match.group(1));
    if (id == null) {
      spans.add(TextSpan(text: match.group(1)));
    } else {
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: InkWell(
            onTap: () => onTap(id),
            child: Text(
              id.key,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
                decorationColor: color,
              ),
            ),
          ),
        ),
      );
    }
    cursor = match.end;
  }
  if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
  return spans;
}
