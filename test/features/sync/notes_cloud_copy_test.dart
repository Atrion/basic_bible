import 'package:basic_bible/src/features/sync/data/drive_extras_api.dart';
import 'package:basic_bible/src/features/sync/data/google_auth_service.dart';
import 'package:basic_bible/src/features/sync/data/google_drive_notes_api.dart';
import 'package:basic_bible/src/features/sync/data/notes_cloud_copy.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth implements GoogleAuthService {
  @override
  Future<String> getAccessToken({bool interactive = false}) async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NotesApi implements DriveNotesApi {
  @override
  Future<List<DriveNoteFile>> listNoteFiles(String accessToken) async => [
    const DriveNoteFile(fileId: 'f1', uuid: 'a', updatedAtMillis: 1),
    const DriveNoteFile(
      fileId: 'f2',
      uuid: 'b',
      updatedAtMillis: 2,
      isDeleted: true,
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ExtrasApi implements DriveExtrasApi {
  final deleted = <String>[];

  @override
  Future<void> deleteExtra(String accessToken, String fileId) async {
    expect(accessToken, 'token');
    deleted.add(fileId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('deleteAll removes every note file, deletion markers included', () async {
    final extras = _ExtrasApi();
    final removed = await NotesCloudCopy(
      auth: _Auth(),
      notesApi: _NotesApi(),
      extrasApi: extras,
    ).deleteAll();
    expect(removed, 2);
    expect(extras.deleted, ['f1', 'f2']);
  });
}
