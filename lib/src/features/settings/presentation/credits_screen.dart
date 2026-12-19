import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/app_info.dart';
import 'package:basic_bible/src/utils/readable_colors.dart';
import 'package:basic_bible/src/widgets/app_about.dart';
import 'package:basic_bible/src/widgets/app_back_button.dart';
import 'package:basic_bible/src/widgets/open_external_link.dart';
import 'package:basic_bible/src/widgets/system_inset_padding.dart';
import 'package:flutter/material.dart';

/// Thanks to PopGTN, who created Basic Bible, the app this one is built on.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(l10n.creditsTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16).withSystemBottom(context),
        children: [
          Text(
            l10n.creditsThanksTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(l10n.creditsThanksBody),
          const SizedBox(height: 20),
          Text(
            l10n.creditsBuiltTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          _Credit(Icons.menu_book, l10n.creditsBuilt1),
          _Credit(Icons.edit_note, l10n.creditsBuilt2),
          _Credit(Icons.download, l10n.creditsBuilt3),
          _Credit(Icons.vertical_split, l10n.creditsBuilt4),
          _Credit(Icons.cloud_sync, l10n.creditsBuilt5),
          _Credit(Icons.link, l10n.creditsBuilt6),
          _Credit(Icons.code, l10n.creditsBuilt7),
          const SizedBox(height: 12),
          Text(
            l10n.creditsFindTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          _LinkTile(
            icon: Icons.person_outline,
            title: l10n.creditsLinkPopGtn,
            url: 'https://github.com/PopGTN',
          ),
          _LinkTile(
            icon: Icons.favorite_border,
            title: l10n.creditsLinkBasicBible,
            url: originalProjectUrl,
          ),
          _LinkTile(
            icon: Icons.code,
            title: l10n.creditsLinkParser,
            url: 'https://github.com/PopGTN/bible_parser_flutter',
          ),
          _LinkTile(
            icon: Icons.library_books_outlined,
            title: l10n.creditsLinkData,
            url: 'https://github.com/PopGTN/bible-data',
          ),
          const Divider(height: 32),
          Text(
            l10n.creditsStrongsTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.strongsLexiconCredit,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          _LinkTile(
            icon: Icons.menu_book_outlined,
            title: l10n.creditsLinkOpenScriptures,
            url: 'https://github.com/openscriptures/strongs',
          ),
          const SizedBox(height: 8),
          Text(
            l10n.strongsStepCredit,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          _LinkTile(
            icon: Icons.menu_book_outlined,
            title: l10n.creditsLinkStep,
            url: 'https://stepbible.github.io/STEPBible-Data/',
          ),
          _LinkTile(
            icon: Icons.translate,
            title: l10n.creditsLinkUbs,
            url: 'https://github.com/ubsicap/ubs-open-license',
          ),
          const Divider(height: 32),
          Text(
            l10n.creditsThisVersionTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.creditsBuiltBy,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          _LinkTile(
            icon: Icons.public,
            title: 'fromgravelhill.ca',
            url: publisherUrl,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.creditsLicenses),
            onTap: () => showAppLicenses(context),
          ),
        ],
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: Theme.of(context).colorScheme.readablePrimary,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.icon, required this.title, required this.url});

  final IconData icon;
  final String title;
  final String url;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () => openExternalLink(url),
    );
  }
}
