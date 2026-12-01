import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/features/prayer/presentation/prayer_backup_actions.dart';
import 'package:basic_bible/src/features/sync/application/view_models/sync_overview_view_models.dart';
import 'package:basic_bible/src/features/sync/application/view_models/sync_view_models.dart';
import 'package:basic_bible/src/features/sync/data/sync_usage.dart';
import 'package:basic_bible/src/features/sync/presentation/notes_backup_tiles.dart';
import 'package:basic_bible/src/features/sync/presentation/sync_settings_section.dart';
import 'package:basic_bible/src/platform/runtime_support.dart';
import 'package:basic_bible/src/widgets/app_back_button.dart';
import 'package:basic_bible/src/widgets/system_inset_padding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Everything about syncing in one place: the Google account, what is synced
/// (notes, prayer list, settings, reading position), how much space each uses
/// on this device and in Google Drive, and a switch and "delete cloud copy"
/// for each. The notes card also holds the notes backup tools.
class SyncBackupScreen extends ConsumerWidget {
  const SyncBackupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(syncControllerProvider.select((s) => s.isSignedIn));
    final usage = ref.watch(syncUsageProvider);
    final report = usage.asData?.value;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Sync & Backup'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16).withSystemBottom(context),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: SyncSettingsSection(),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'What is synced',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            signedIn
                ? 'Stored in a hidden app folder in your own Google Drive. '
                      'Only this app can see it. Each item has its own switch.'
                : 'Sign in above to sync. Until then everything stays on '
                      'this device only.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          const _SyncCard(
            category: SyncCategory.notes,
            icon: Icons.sticky_note_2_outlined,
            title: 'Notes & highlights',
            about: 'Your notes and highlights. The newest edit wins.',
          ),
          const _SyncCard(
            category: SyncCategory.prayer,
            icon: Icons.volunteer_activism_outlined,
            title: 'Prayer list',
            about: 'Names and requests on your prayer list.',
          ),
          const _SyncCard(
            category: SyncCategory.settings,
            icon: Icons.tune_outlined,
            title: 'Settings',
            about: 'Appearance, reading and display settings.',
          ),
          const _SyncCard(
            category: SyncCategory.position,
            icon: Icons.bookmark_outline,
            title: 'Reading position',
            about:
                'Where you stopped reading. Another device only offers to '
                'continue there; it never jumps by itself.',
          ),
          if (signedIn) ...[
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Total in Google Drive'),
                subtitle: usage.hasError
                    ? const Text('Could not read Drive usage. Try Sync now.')
                    : null,
                trailing: report == null
                    ? (usage.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : null)
                    : Text(
                        formatBytes(report.totalBytes),
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

StateNotifierProvider<SyncCategoryEnabledNotifier, bool> _enabledProviderFor(
  SyncCategory category,
) => switch (category) {
  SyncCategory.notes => syncNotesEnabledProvider,
  SyncCategory.prayer => syncPrayerEnabledProvider,
  SyncCategory.settings => syncSettingsEnabledProvider,
  SyncCategory.position => syncPositionEnabledProvider,
};

/// One synced item: what is on this device and in Drive, a switch, and
/// "Delete cloud copy". Notes also get the backup tools.
class _SyncCard extends ConsumerWidget {
  const _SyncCard({
    required this.category,
    required this.icon,
    required this.title,
    required this.about,
  });

  final SyncCategory category;
  final IconData icon;
  final String title;
  final String about;

  Future<void> _deleteCloud(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete cloud copy of $title?'),
        content: const Text(
          'This removes it from your Google Drive and turns syncing for it '
          'off on this device. What is on this device is not touched. Other '
          'devices keep their copy and can upload it again if you switch '
          'syncing back on there.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (category == SyncCategory.notes) {
        await ref.read(notesCloudCopyProvider).deleteAll();
        await ref
            .read(syncNotesEnabledProvider.notifier)
            .setEnabled(false);
      } else {
        await ref.read(extrasSyncRepositoryProvider).deleteCloudCopy(category);
        ref.read(_enabledProviderFor(category).notifier).reload();
      }
      ref.invalidate(syncUsageProvider);
      messenger.showSnackBar(
        SnackBar(content: Text('$title removed from Google Drive.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Delete failed: $e')));
    }
  }

  Future<void> _setEnabled(WidgetRef ref, bool value, bool signedIn) async {
    await ref.read(_enabledProviderFor(category).notifier).setEnabled(value);
    // Switching an item back on brings it up to date straight away.
    if (value && signedIn) {
      await ref.read(syncControllerProvider.notifier).triggerSync();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      syncControllerProvider.select((s) => s.isSignedIn),
    );
    final enabled = ref.watch(_enabledProviderFor(category));
    final facts = ref.watch(localSyncFactsProvider);
    final cloud = ref.watch(syncUsageProvider).asData?.value?.of(category);
    final notes = ref.watch(annotationStorageSummaryProvider).asData?.value;

    final localText = switch (category) {
      SyncCategory.notes =>
        notes == null
            ? 'Calculating…'
            : '${notes.activeNotes} ${notes.activeNotes == 1 ? 'note' : 'notes'}'
                  ' • ${formatBytes(notes.databaseBytes)}',
      SyncCategory.prayer =>
        '${facts.prayer.items} ${facts.prayer.items == 1 ? 'prayer' : 'prayers'}'
            ' • ${formatBytes(facts.prayer.bytes)}',
      SyncCategory.settings =>
        '${facts.settings.items} settings • ${formatBytes(facts.settings.bytes)}',
      SyncCategory.position => facts.positionLabel ?? 'Nothing read yet',
    };
    final noun = category == SyncCategory.notes ? 'note' : 'prayer';
    final cloudText = cloud == null
        ? '…'
        : cloud.files == 0
        ? 'Nothing stored'
        : switch (category) {
            SyncCategory.notes || SyncCategory.prayer =>
              '${cloud.liveFiles} ${cloud.liveFiles == 1 ? noun : '${noun}s'}'
                  '${cloud.deletedFiles > 0 ? ' + ${cloud.deletedFiles} deletion markers' : ''}'
                  ' • ${formatBytes(cloud.bytes)}',
            _ => formatBytes(cloud.bytes),
          };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardTitle(icon: icon, title: title),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(about, style: Theme.of(context).textTheme.bodySmall),
            ),
            _Line('On this device', localText),
            if (signedIn) _Line('In Google Drive', cloudText),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Sync this'),
              subtitle: const Text('This device only'),
              value: enabled,
              onChanged: (v) => _setEnabled(ref, v, signedIn),
            ),
            if (signedIn && (cloud?.files ?? 0) > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _deleteCloud(context, ref),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete cloud copy'),
                ),
              ),
            if (category == SyncCategory.notes) const _NotesTools(),
            if (category == SyncCategory.prayer) const _PrayerBackupRow(),
          ],
        ),
      ),
    );
  }
}

/// Export and import of the prayer list (same actions as its own screen).
class _PrayerBackupRow extends ConsumerWidget {
  const _PrayerBackupRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t.prayerBackupHint, style: Theme.of(context).textTheme.bodySmall),
        Wrap(
          spacing: 8,
          children: [
            if (!isWebRuntime)
              TextButton.icon(
                onPressed: () => PrayerBackupActions.export(context, ref),
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(t.prayerBackupExport),
              ),
            TextButton.icon(
              onPressed: () => PrayerBackupActions.import(context, ref),
              icon: const Icon(Icons.download_outlined),
              label: Text(t.prayerBackupImport),
            ),
          ],
        ),
      ],
    );
  }
}

/// Export, import, clean up and reset: folded away so the page stays short.
class _NotesTools extends StatelessWidget {
  const _NotesTools();

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: const ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      leading: Icon(Icons.build_outlined),
      title: Text('Notes backup & tools'),
      subtitle: Text('Export, import, clean up or reset notes on this device'),
      children: [NotesBackupTiles(showStorage: false)],
    ),
  );
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon),
        const SizedBox(width: 8),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Flexible(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    ),
  );
}
