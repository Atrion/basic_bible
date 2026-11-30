import 'package:basic_bible/src/features/sync/application/view_models/sync_overview_view_models.dart';
import 'package:basic_bible/src/features/sync/application/view_models/sync_view_models.dart';
import 'package:basic_bible/src/features/sync/data/sync_usage.dart';
import 'package:basic_bible/src/features/sync/presentation/notes_backup_tiles.dart';
import 'package:basic_bible/src/features/sync/presentation/sync_settings_section.dart';
import 'package:basic_bible/src/widgets/app_back_button.dart';
import 'package:basic_bible/src/widgets/system_inset_padding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Everything about syncing in one place: the Google account, what is synced
/// (notes, prayer list, settings, reading position), how much space each uses
/// on this device and in Google Drive, per-item switches, and the notes
/// backup tools.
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
          const SyncSettingsSection(),
          const SizedBox(height: 24),
          const Text(
            'What is synced',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            signedIn
                ? 'Stored in a hidden app folder in your own Google Drive. '
                      'Only this app can see it.'
                : 'Sign in above to sync. Until then everything stays on '
                      'this device only.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          const _NotesCard(),
          const _ExtraCard(
            category: SyncCategory.prayer,
            icon: Icons.volunteer_activism_outlined,
            title: 'Prayer list',
          ),
          const _ExtraCard(
            category: SyncCategory.settings,
            icon: Icons.tune_outlined,
            title: 'Settings',
          ),
          const _ExtraCard(
            category: SyncCategory.position,
            icon: Icons.bookmark_outline,
            title: 'Reading position',
          ),
          if (signedIn) ...[
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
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
          ],
          const SizedBox(height: 16),
          const Text(
            'Notes backup',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const NotesBackupTiles(),
        ],
      ),
    );
  }
}

class _NotesCard extends ConsumerWidget {
  const _NotesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(syncControllerProvider.select((s) => s.isSignedIn));
    final local = ref.watch(annotationStorageSummaryProvider).asData?.value;
    final cloud = ref.watch(syncUsageProvider).asData?.value?.of(
      SyncCategory.notes,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _CardTitle(icon: Icons.sticky_note_2_outlined, title: 'Notes & highlights'),
            _Line(
              'On this device',
              local == null
                  ? 'Calculating…'
                  : '${local.activeNotes} notes • ${formatBytes(local.databaseBytes)}',
            ),
            if (signedIn)
              _Line(
                'In Google Drive',
                cloud == null
                    ? '…'
                    : '${cloud.liveFiles} notes • ${formatBytes(cloud.bytes)}',
              ),
            Text(
              'Notes sync whenever you are signed in. Use the notes backup '
              'tools below to clear or export them.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

StateNotifierProvider<SyncCategoryEnabledNotifier, bool> _enabledProviderFor(
  SyncCategory category,
) => switch (category) {
  SyncCategory.prayer => syncPrayerEnabledProvider,
  SyncCategory.settings => syncSettingsEnabledProvider,
  _ => syncPositionEnabledProvider,
};

class _ExtraCard extends ConsumerWidget {
  const _ExtraCard({
    required this.category,
    required this.icon,
    required this.title,
  });

  final SyncCategory category;
  final IconData icon;
  final String title;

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
      await ref.read(extrasSyncRepositoryProvider).deleteCloudCopy(category);
      ref.read(_enabledProviderFor(category).notifier).reload();
      ref.invalidate(syncUsageProvider);
      messenger.showSnackBar(
        SnackBar(content: Text('$title removed from Google Drive.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Delete failed: $e')));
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

    final local = switch (category) {
      SyncCategory.prayer => facts.prayer,
      SyncCategory.settings => facts.settings,
      _ => facts.position,
    };
    final localText = switch (category) {
      SyncCategory.prayer =>
        '${local.items} ${local.items == 1 ? 'prayer' : 'prayers'}'
            ' • ${formatBytes(local.bytes)}',
      SyncCategory.settings =>
        '${local.items} settings • ${formatBytes(local.bytes)}',
      _ => facts.positionLabel ?? 'Nothing read yet',
    };
    final cloudText = cloud == null
        ? '…'
        : cloud.files == 0
        ? 'Nothing stored'
        : switch (category) {
            SyncCategory.prayer =>
              '${cloud.liveFiles} ${cloud.liveFiles == 1 ? 'prayer' : 'prayers'}'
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
            _Line('On this device', localText),
            if (signedIn) _Line('In Google Drive', cloudText),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Sync this'),
              subtitle: const Text('This device only'),
              value: enabled,
              onChanged: (v) => ref
                  .read(_enabledProviderFor(category).notifier)
                  .setEnabled(v),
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
          ],
        ),
      ),
    );
  }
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
