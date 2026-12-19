import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<File> _file(String name) async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory(p.join(base.path, 'strongs_meanings'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return File(p.join(dir.path, name));
}

/// The saved copy called [name], or null when there is none.
Future<Uint8List?> readSavedStrongsMeanings(String name) async {
  try {
    final file = await _file(name);
    return await file.exists() ? await file.readAsBytes() : null;
  } on Object {
    return null;
  }
}

/// Saves [bytes] as [name], replacing older copies of the same language
/// (their names start with the same `meanings_xx_`).
Future<void> saveStrongsMeanings(String name, Uint8List bytes) async {
  try {
    final file = await _file(name);
    final prefix = name.substring(0, name.lastIndexOf('_') + 1);
    await for (final other in file.parent.list()) {
      final base = p.basename(other.path);
      if (other is File && base != name && base.startsWith(prefix)) {
        await other.delete();
      }
    }
    final temp = File('${file.path}.part');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  } on Object {
    // A copy that cannot be saved is downloaded again next time.
  }
}
