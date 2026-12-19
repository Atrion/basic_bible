import 'dart:typed_data';

/// The web build keeps no files: a meanings file is downloaded again in each
/// session (about 1 MB, once, when the first word is looked up).
Future<Uint8List?> readSavedStrongsMeanings(String name) async => null;

Future<void> saveStrongsMeanings(String name, Uint8List bytes) async {}
