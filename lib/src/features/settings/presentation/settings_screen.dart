import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/features/annotations/application/view_models/annotation_preferences_view_models.dart';
import 'package:basic_bible/src/features/hymns/presentation/hymn_display_settings.dart';
import 'package:basic_bible/src/features/reader/application/view_models/reader_preferences_view_models.dart';
import 'package:basic_bible/src/features/reader/application/view_models/split_view_view_models.dart';
import 'package:basic_bible/src/features/settings/application/view_models/book_name_view_models.dart';
import 'package:basic_bible/src/utils/reference_utils.dart';
import 'package:basic_bible/src/features/settings/application/view_models/reader_display_preferences_view_models.dart';
import 'package:basic_bible/src/app_info.dart';
import 'package:basic_bible/src/widgets/open_external_link.dart';
import 'package:basic_bible/src/widgets/horizontal_mouse_scroll_list.dart';
import 'package:basic_bible/src/widgets/legal_links.dart';
import 'package:basic_bible/src/widgets/theme_preview_card.dart';
import 'package:basic_bible/src/widgets/app_about.dart';
import 'package:basic_bible/src/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:basic_bible/src/features/settings/application/view_models/language_view_model.dart';
import 'package:basic_bible/src/features/settings/application/view_models/theme_view_model.dart';
import 'package:go_router/go_router.dart';

/// Settings as a tab of the home shell (bottom navigation). It has no
/// Scaffold/AppBar of its own: HomeScreen provides them.
class SettingsTab extends ConsumerWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.watch(themeProvider);
    final selectedLanguage = ref.watch(languageProvider);
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    // Each language is named in its own language so people can find theirs.
    const languages = {
      'en': 'English',
      'es': 'Español',
      'fr': 'Français',
      'de': 'Deutsch',
      'zh': '中文',
    };

    // Scaffold removes the bottom inset from the body when the bottom
    // navigation bar is showing, and keeps it on wide layouts (no bottom
    // bar), so this is correct in both cases.
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Theme Section
          Text(
            AppLocalizations.of(context)!.theme,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 146,
            child: HorizontalMouseScrollList(
              children: [
                for (final themeMode in AppThemeMode.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ThemePreviewCard(
                      mode: themeMode,
                      selected: currentTheme == themeMode,
                      onTap: () {
                        ref.read(themeProvider.notifier).setTheme(themeMode);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Language Section
          Text(
            AppLocalizations.of(context)!.language,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            children: languages.entries.map((entry) {
              final isSelected = selectedLanguage == entry.key;
              return _SettingsChoiceChip(
                label: entry.value,
                isSelected: isSelected,
                colors: colors,
                onSelected: () {
                  ref.read(languageProvider.notifier).setLanguage(entry.key);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(l10n.settingsBibleViewerSection),
            subtitle: Text(l10n.settingsBibleViewerSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/settings/reading'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: Text(l10n.settingsNotesSection),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/settings/notes'),
          ),
          if (kShowHymnsTab)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.library_music_outlined),
              title: Text(l10n.hymnsTab),
              subtitle: Text(l10n.manageRepositoriesSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/home/settings/hymns'),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_sync_outlined),
            title: Text(l10n.settingsSyncBackupTitle),
            subtitle: Text(l10n.settingsSyncBackupSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/sync'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.developer_mode_outlined),
            title: Text(l10n.settingsAdvancedTitle),
            subtitle: Text(l10n.settingsAdvancedSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/advanced-settings'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.settingsAboutHelpTitle),
            subtitle: Text(l10n.settingsAboutHelpSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/settings/about'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.gavel_outlined),
            title: Text(l10n.settingsLegalPrivacyTitle),
            subtitle: Text(l10n.settingsLegalPrivacySubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/settings/legal-privacy'),
          ),
        ],
      ),
    );
  }
}

/// A Settings sub-page, reached from the Settings tab.
class ReadingSettingsScreen extends ConsumerWidget {
  const ReadingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final bookNameMode = ref.watch(bookNameModeProvider);
    final showBookIntroductions = ref.watch(showBookIntroductionsProvider);
    final showVerseSelector = ref.watch(showVerseSelectorProvider);
    final boldDivineName = ref.watch(boldDivineNameProvider);
    final boldWordsOfJesus = ref.watch(boldWordsOfJesusProvider);
    final underlineProperNames = ref.watch(underlineProperNamesProvider);
    final underlineWordMetadata = ref.watch(underlineWordMetadataProvider);
    final useSourceBoldStyling = ref.watch(useSourceBoldStylingProvider);
    final showSourceDetails = ref.watch(showSourceDetailsProvider);
    final bracketTranslatorAdditions = ref.watch(
      bracketTranslatorAdditionsProvider,
    );
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: '/home'),
        title: Text(l10n.settingsBibleViewerSection),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsBookNamesTitle),
            subtitle: Text(l10n.settingsBookNamesSubtitle),
          ),
          Wrap(
            spacing: 12,
            children: [
              for (final (mode, label) in [
                (BookNameMode.translation, l10n.bookNamesFromTranslation),
                (BookNameMode.appLanguage, l10n.bookNamesAppLanguage),
                (BookNameMode.both, l10n.bookNamesBoth),
              ])
                _SettingsChoiceChip(
                  label: label,
                  isSelected: bookNameMode == mode,
                  colors: colors,
                  onSelected: () =>
                      ref.read(bookNameModeProvider.notifier).setMode(mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsShowIntroductionsTitle),
            subtitle: Text(l10n.settingsShowIntroductionsSubtitle),
            value: showBookIntroductions,
            onChanged: (value) {
              ref
                  .read(showBookIntroductionsProvider.notifier)
                  .setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsBoldDivineNameTitle),
            subtitle: Text(l10n.settingsBoldDivineNameSubtitle),
            value: boldDivineName,
            onChanged: (value) {
              ref.read(boldDivineNameProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(AppLocalizations.of(context)!.boldWordsOfJesusTitle),
            subtitle: Text(
              AppLocalizations.of(context)!.boldWordsOfJesusSubtitle,
            ),
            value: boldWordsOfJesus,
            onChanged: (value) {
              ref.read(boldWordsOfJesusProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsUnderlineProperNamesTitle),
            subtitle: Text(l10n.settingsUnderlineProperNamesSubtitle),
            value: underlineProperNames,
            onChanged: (value) {
              ref.read(underlineProperNamesProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsHighlightStrongsTitle),
            subtitle: Text(l10n.settingsHighlightStrongsSubtitle),
            value: underlineWordMetadata,
            onChanged: (value) {
              ref
                  .read(underlineWordMetadataProvider.notifier)
                  .setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsStrongsMorphologyTitle),
            subtitle: Text(l10n.settingsStrongsMorphologySubtitle),
            value: ref.watch(strongsMorphologyProvider),
            onChanged: (value) {
              ref.read(strongsMorphologyProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsStrongsVariantsTitle),
            subtitle: Text(l10n.settingsStrongsVariantsSubtitle),
            value: ref.watch(strongsVariantsProvider),
            onChanged: (value) {
              ref.read(strongsVariantsProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsStrongsNamesTitle),
            subtitle: Text(l10n.settingsStrongsNamesSubtitle),
            value: ref.watch(strongsNamesProvider),
            onChanged: (value) {
              ref.read(strongsNamesProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsBracketAdditionsTitle),
            subtitle: Text(l10n.settingsBracketAdditionsSubtitle),
            value: bracketTranslatorAdditions,
            onChanged: (value) {
              ref
                  .read(bracketTranslatorAdditionsProvider.notifier)
                  .setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsSourceBoldTitle),
            subtitle: Text(l10n.settingsSourceBoldSubtitle),
            value: useSourceBoldStyling,
            onChanged: (value) {
              ref.read(useSourceBoldStylingProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsSourceDetailsTitle),
            subtitle: Text(l10n.settingsSourceDetailsSubtitle),
            value: showSourceDetails,
            onChanged: (value) {
              ref.read(showSourceDetailsProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsVerseSelectorTitle),
            subtitle: Text(l10n.settingsVerseSelectorSubtitle),
            value: showVerseSelector,
            onChanged: (value) {
              ref.read(showVerseSelectorProvider.notifier).setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(AppLocalizations.of(context)!.splitFollowMainTitle),
            subtitle: Text(
              AppLocalizations.of(context)!.splitFollowMainSubtitle,
            ),
            value: ref.watch(splitPaneFollowsMainProvider),
            onChanged: (value) => ref
                .read(splitPaneFollowsMainProvider.notifier)
                .setEnabled(value),
          ),
        ],
      ),
    );
  }
}

/// A Settings sub-page, reached from the Settings tab.
class NotesSettingsScreen extends ConsumerWidget {
  const NotesSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final confirmRemoveLinkedVerse = ref.watch(
      confirmRemoveLinkedVerseProvider,
    );
    final showNotesAcrossTranslations = ref.watch(
      showNotesAcrossTranslationsProvider,
    );
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: '/home'),
        title: Text(l10n.settingsNotesSection),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.settingsConfirmUnlinkTitle),
            subtitle: Text(l10n.settingsConfirmUnlinkSubtitle),
            value: confirmRemoveLinkedVerse,
            onChanged: (value) {
              ref
                  .read(confirmRemoveLinkedVerseProvider.notifier)
                  .setEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.showNotesAcrossTranslationsTitle),
            subtitle: Text(l10n.showNotesAcrossTranslationsSubtitle),
            value: showNotesAcrossTranslations,
            onChanged: (value) {
              ref
                  .read(showNotesAcrossTranslationsProvider.notifier)
                  .setEnabled(value);
            },
          ),
        ],
      ),
    );
  }
}

/// A Settings sub-page, reached from the Settings tab.
class HymnSettingsScreen extends ConsumerWidget {
  const HymnSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: '/home'),
        title: Text(l10n.hymnsTab),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const HymnDisplaySettingsPanel(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dns_outlined),
            title: Text(l10n.manageRepositories),
            subtitle: Text(l10n.manageRepositoriesSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/hymns/repos'),
          ),
        ],
      ),
    );
  }
}

/// A Settings sub-page, reached from the Settings tab.
class AboutHelpScreen extends ConsumerWidget {
  const AboutHelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: '/home'),
        title: Text(l10n.settingsAboutHelpTitle),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.about),
            onTap: () => showAppAbout(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.favorite_border),
            title: Text(l10n.creditsTitle),
            onTap: () => context.push('/home/credits'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.menuHelp),
            onTap: () => context.push('/coming-soon/help'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.code),
            title: Text(l10n.menuGitHubRepository),
            onTap: () => openExternalLink(appRepositoryUrl),
          ),
        ],
      ),
    );
  }
}

/// A Settings sub-page, reached from the Settings tab.
class LegalPrivacyScreen extends ConsumerWidget {
  const LegalPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: '/home'),
        title: Text(l10n.settingsLegalPrivacyTitle),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: Text(AppLocalizations.of(context)!.openSourceLicensesTitle),
            subtitle: Text(
              AppLocalizations.of(context)!.openSourceLicensesSubtitle,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showAppLicenses(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.gavel_outlined),
            title: Text(AppLocalizations.of(context)!.legalTitle),
            subtitle: Text(AppLocalizations.of(context)!.legalSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/home/settings/legal'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.privacyPolicyTitle),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => openPrivacyPolicy(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.article_outlined),
            title: Text(l10n.termsOfServiceTitle),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => openTermsOfService(context),
          ),
        ],
      ),
    );
  }
}

class _SettingsChoiceChip extends StatelessWidget {
  const _SettingsChoiceChip({
    required this.label,
    required this.isSelected,
    required this.colors,
    required this.onSelected,
  });

  final String label;
  final bool isSelected;
  final ColorScheme colors;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      selectedColor: colors.surfaceContainerHighest,
      backgroundColor: colors.surfaceContainerLow,
      side: BorderSide(
        color: isSelected ? colors.onSurface : colors.outlineVariant,
      ),
      labelStyle: TextStyle(
        color: isSelected ? colors.onSurface : colors.onSurfaceVariant,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }
}
