import 'dart:convert';

import 'package:basic_bible/src/platform/runtime_support.dart';
import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

const _typeGroup = XTypeGroup(
  label: 'Prayer list',
  extensions: ['json', 'txt'],
);

/// Hands [content] to the user: the share sheet on phones, a save dialog on
/// desktop. Returns false when the save dialog was cancelled. Not available in
/// the browser (callers hide it there).
Future<bool> savePrayerBackupFile({
  required String content,
  required String fileName,
  required String shareSubject,
}) async {
  final file = XFile.fromData(
    utf8.encode(content),
    mimeType: 'application/json',
    name: fileName,
  );
  if (isMobileRuntime) {
    await Share.shareXFiles(
      [file],
      fileNameOverrides: [fileName],
      subject: shareSubject,
    );
    return true;
  }
  final location = await getSaveLocation(
    suggestedName: fileName,
    acceptedTypeGroups: const [
      XTypeGroup(label: 'Prayer list (JSON)', extensions: ['json']),
    ],
  );
  if (location == null) return false;
  await file.saveTo(location.path);
  return true;
}

/// Lets the user pick a prayer list file and returns its text, or null when
/// the picker was cancelled.
Future<String?> pickPrayerBackupFile() async {
  final picked = await openFile(acceptedTypeGroups: const [_typeGroup]);
  if (picked == null) return null;
  return picked.readAsString();
}
