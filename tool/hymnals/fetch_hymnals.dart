// Downloads the hymn books that ship inside the app from the From Gravel Hill
// hymn site's catalog (https://hymns.fromgravelhill.ca/bible-repo/index.json)
// into assets/hymnals/, checking each file's size and SHA-256 against the
// catalog. Built and maintained by From Gravel Hill Enterprises
// (https://fromgravelhill.ca/).
//
//   dart run tool/hymnals/fetch_hymnals.dart [id ...]
//
// With no ids it fetches the books in [defaultIds]: the ones listed in
// kBundledHymnals (lib/src/features/hymns/data/hymnal_repository.dart). The
// files are gitignored; every build workflow and `make hymnals` runs this
// first. It stops with a non-zero exit code if anything is missing or does
// not match, so a build can never ship without its hymn books by accident.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const defaultIds = ['bhb', 'nbhb', 'ghb-2001'];
const indexUrl = String.fromEnvironment(
  'HYMNAL_REPO_URL',
  defaultValue: 'https://hymns.fromgravelhill.ca/bible-repo/index.json',
);

Future<List<int>> _get(HttpClient client, String url) async {
  final request = await client.getUrl(Uri.parse(url));
  final response = await request.close().timeout(const Duration(seconds: 60));
  if (response.statusCode != 200) {
    throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
  }
  final bytes = BytesBuilder();
  await for (final chunk in response) {
    bytes.add(chunk);
  }
  return bytes.takeBytes();
}

Future<void> main(List<String> args) async {
  final ids = args.isEmpty ? defaultIds : args;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  try {
    final index =
        jsonDecode(utf8.decode(await _get(client, indexUrl)))
            as Map<String, dynamic>;
    final books = {
      for (final item in (index['hymnals'] as List).cast<Map>())
        item['id'] as String: Map<String, dynamic>.from(item),
    };
    final target = Directory('assets/hymnals')..createSync(recursive: true);
    var failed = false;
    for (final id in ids) {
      final entry = books[id];
      if (entry == null) {
        stderr.writeln('$id: not in the catalog at $indexUrl');
        failed = true;
        continue;
      }
      try {
        final bytes = await _get(client, entry['downloadUrl'] as String);
        final sum = sha256.convert(bytes).toString();
        if (bytes.length != entry['sizeBytes'] || sum != entry['sha256']) {
          stderr.writeln(
            '$id: the download does not match the catalog '
            '(${bytes.length} bytes, sha256 $sum)',
          );
          failed = true;
          continue;
        }
        File('${target.path}/$id.json.gz').writeAsBytesSync(bytes);
        stdout.writeln('$id: ${bytes.length} bytes, verified');
      } on Object catch (error) {
        stderr.writeln('$id: $error');
        failed = true;
      }
    }
    if (failed) exit(1);
  } finally {
    client.close();
  }
}
