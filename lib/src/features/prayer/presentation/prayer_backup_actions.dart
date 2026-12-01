import 'package:basic_bible/l10n/app_localizations.dart';
import 'package:basic_bible/src/features/prayer/application/prayer_list_view_model.dart';
import 'package:basic_bible/src/features/prayer/data/prayer_backup.dart';
import 'package:basic_bible/src/features/prayer/data/prayer_backup_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Export / import of the prayer list, shared by the prayer list screen and
/// the Sync & Backup page.
class PrayerBackupActions {
  const PrayerBackupActions._();

  static void _say(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static String _reason(Object error) =>
      error is FormatException ? error.message : '$error';

  static Future<void> export(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    final items = ref.read(prayerListProvider);
    if (items.isEmpty) {
      _say(context, t.prayerBackupEmpty);
      return;
    }
    try {
      final date = DateTime.now().toIso8601String().split('T').first;
      final saved = await savePrayerBackupFile(
        content: encodePrayerBackup(items),
        fileName: 'from_gravel_hill_prayer_list_$date.json',
        shareSubject: t.prayerBackupSubject,
      );
      if (saved && context.mounted) _say(context, t.prayerBackupExported);
    } catch (e) {
      if (context.mounted) _say(context, t.prayerBackupExportFailed('$e'));
    }
  }

  static Future<void> import(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    final notifier = ref.read(prayerListProvider.notifier);
    try {
      final content = await pickPrayerBackupFile();
      if (content == null) return;
      final entries = parsePrayerBackup(content);
      final result = await notifier.importItems(entries);
      if (!context.mounted) return;
      _say(
        context,
        result.applied == 0
            ? t.prayerBackupImportNothing(result.total)
            : t.prayerBackupImportApplied(result.applied, result.total),
      );
    } on FormatException {
      if (context.mounted) _say(context, t.prayerBackupInvalid);
    } catch (e) {
      if (context.mounted) _say(context, t.prayerBackupImportFailed(_reason(e)));
    }
  }
}
