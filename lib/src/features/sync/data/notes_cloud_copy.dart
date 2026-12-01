import 'package:basic_bible/src/features/sync/data/drive_extras_api.dart';
import 'package:basic_bible/src/features/sync/data/google_auth_service.dart';
import 'package:basic_bible/src/features/sync/data/google_drive_notes_api.dart';

/// Removes the synced copy of the notes from the user's hidden Drive folder.
/// Notes on this device are never touched.
class NotesCloudCopy {
  NotesCloudCopy({
    required GoogleAuthService auth,
    required DriveNotesApi notesApi,
    required DriveExtrasApi extrasApi,
  }) : _auth = auth,
       _notesApi = notesApi,
       _extrasApi = extrasApi;

  final GoogleAuthService _auth;
  final DriveNotesApi _notesApi;
  final DriveExtrasApi _extrasApi;

  /// Deletes every note file (including deletion markers) and returns how
  /// many files were removed.
  Future<int> deleteAll() async {
    final token = await _auth.getAccessToken();
    final files = await _notesApi.listNoteFiles(token);
    for (final file in files) {
      await _extrasApi.deleteExtra(token, file.fileId);
    }
    return files.length;
  }
}
