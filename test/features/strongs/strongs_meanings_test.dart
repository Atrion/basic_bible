import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipEncoder;
import 'package:basic_bible/src/features/settings/application/view_models/language_view_model.dart';
import 'package:basic_bible/src/features/strongs/application/strongs_meanings_providers.dart';
import 'package:basic_bible/src/features/strongs/application/strongs_providers.dart';
import 'package:basic_bible/src/features/strongs/data/strongs_meanings.dart';
import 'package:basic_bible/src/features/strongs/data/strongs_meanings_manifest.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _gzip(Object json) => Uint8List.fromList(
  GZipEncoder().encodeBytes(utf8.encode(jsonEncode(json))),
);

final _ubs = {
  'source': 'ubs',
  'revision': 'test',
  'senses': {
    'G1': [
      [
        'alfa, el primero, el principio',
        'el primero de una serie, con implicaciones de ser importante',
      ],
    ],
    'H7225': [
      ['principio', 'punto en el tiempo'],
      ['lo mejor'],
    ],
    'X1': [
      ['not a strongs number'],
    ],
  },
};

final _glosses = {
  'source': 'stepbible-glosses',
  'language': 'de',
  'glosses': {'father': 'Vater', 'empty': '  '},
};

StrongsEntry _entry(String key, {String? gloss}) => StrongsEntry(
  id: StrongsId.tryParse(key)!,
  word: 'w',
  transliteration: 't',
  pronunciation: 'p',
  gloss: gloss,
);

StrongsMeaningsFile _fileFor(Uint8List bytes, {String language = 'es'}) =>
    StrongsMeaningsFile(
      language: language,
      kind: StrongsMeaningsKind.ubs,
      size: bytes.length,
      sha256: sha256.convert(bytes).toString(),
    );

void main() {
  group('the published list', () {
    test('has the four languages, each pinned by size and checksum', () {
      expect(kStrongsMeaningsFiles.keys.toSet(), {'de', 'es', 'fr', 'zh'});
      for (final file in kStrongsMeaningsFiles.values) {
        expect(file.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(file.size, greaterThan(50000));
        expect(file.url.scheme, 'https');
        expect(file.url.host, 'raw.githubusercontent.com');
        expect(file.url.path, contains('/strongs/meanings_${file.language}'));
        expect(file.url.path, startsWith('/Atrion/bible-data/main/strongs/'));
      }
      expect(strongsMeaningsFileFor('en'), isNull);
      expect(
        strongsMeaningsFileFor('de')!.kind,
        StrongsMeaningsKind.translatedGlosses,
      );
      expect(strongsMeaningsFileFor('zh')!.kind, StrongsMeaningsKind.ubs);
    });
  });

  group('StrongsMeaningsData.decode', () {
    test('reads UBS senses and skips what is not a Strong\'s number', () {
      final data = StrongsMeaningsData.decode(_gzip(_ubs));
      expect(data.kind, StrongsMeaningsKind.ubs);
      expect(data.senses.keys, {'G1', 'H7225'});
      expect(data.senses['H7225']!.map((s) => s.gloss), [
        'principio',
        'lo mejor',
      ]);
      expect(data.senses['H7225']!.last.meaning, isNull);
    });

    test('reads translated glosses and drops empty ones', () {
      final data = StrongsMeaningsData.decode(_gzip(_glosses));
      expect(data.kind, StrongsMeaningsKind.translatedGlosses);
      expect(data.glosses, {'father': 'Vater'});
    });

    test('refuses anything else', () {
      expect(
        () => StrongsMeaningsData.decode(Uint8List.fromList([1, 2, 3])),
        throwsFormatException,
      );
      expect(
        () => StrongsMeaningsData.decode(_gzip({'source': 'new-format'})),
        throwsFormatException,
      );
      expect(
        () =>
            StrongsMeaningsData.decode(_gzip({'source': 'ubs', 'senses': {}})),
        throwsFormatException,
      );
      expect(
        () => StrongsMeaningsData.decode(_gzip([1])),
        throwsFormatException,
      );
    });
  });

  group('localizeStrongsEntry', () {
    test(
      'UBS meanings replace the gloss (the first sense) and list the senses',
      () {
        final data = StrongsMeaningsData.decode(_gzip(_ubs));
        final local = data.localize(_entry('H7225', gloss: 'beginning'));
        expect(local.gloss, 'principio');
        expect(local.senses, hasLength(2));
        expect(local.meaningSource, StrongsMeaningSource.ubs);
        expect(local.word, 'w');
      },
    );

    test('translated glosses translate the gloss and keep it otherwise', () {
      final data = StrongsMeaningsData.decode(_gzip(_glosses));
      final local = data.localize(_entry('H1', gloss: 'father'));
      expect(local.gloss, 'Vater');
      expect(local.meaningSource, StrongsMeaningSource.translatedGlosses);
      expect(local.senses, isEmpty);

      final unknown = _entry('H2', gloss: 'no translation');
      expect(data.localize(unknown), same(unknown));
      final noGloss = _entry('H3');
      expect(data.localize(noGloss), same(noGloss));
    });

    test('a number the UBS file lacks stays English', () {
      final data = StrongsMeaningsData.decode(_gzip(_ubs));
      final entry = _entry('G999', gloss: 'thing');
      expect(data.localize(entry), same(entry));
    });
  });

  group('loadStrongsMeanings', () {
    final bytes = _gzip(_ubs);
    final file = _fileFor(bytes);
    var requests = 0;
    StrongsMeaningsDownloader downloader([Uint8List? body]) =>
        StrongsMeaningsDownloader(
          client: MockClient((request) async {
            requests++;
            return http.Response.bytes(body ?? bytes, 200);
          }),
        );

    setUp(() => requests = 0);

    test(
      'downloads, then saves under a name that carries the checksum',
      () async {
        final saved = <String, Uint8List>{};
        final data = await loadStrongsMeanings(
          file,
          downloader: downloader(),
          read: (_) async => null,
          save: (name, b) async => saved[name] = b,
        );
        expect(data.senses, isNotEmpty);
        expect(requests, 1);
        expect(saved.keys.single, startsWith('meanings_es_'));
        expect(saved.keys.single, contains(file.sha256.substring(0, 12)));
      },
    );

    test('a saved copy with the right checksum needs no download', () async {
      final data = await loadStrongsMeanings(
        file,
        downloader: downloader(),
        read: (_) async => bytes,
        save: (_, _) async => fail('nothing to save'),
      );
      expect(data.senses, isNotEmpty);
      expect(requests, 0);
    });

    test('a damaged saved copy is replaced by a fresh download', () async {
      final damaged = Uint8List.fromList([...bytes]..[10] ^= 0xff);
      final saved = <String>[];
      await loadStrongsMeanings(
        file,
        downloader: downloader(),
        read: (_) async => damaged,
        save: (name, _) async => saved.add(name),
      );
      expect(requests, 1);
      expect(saved, hasLength(1));
    });

    test(
      'a download with the wrong checksum is refused and not saved',
      () async {
        await expectLater(
          loadStrongsMeanings(
            file,
            downloader: downloader(_gzip(_glosses)),
            read: (_) async => null,
            save: (_, _) async => fail('must not save'),
          ),
          throwsA(anything),
        );
      },
    );
  });

  group('strongsLocalEntryProvider', () {
    final id = StrongsId.tryParse('H7225')!;
    final english = _entry('H7225', gloss: 'beginning');

    Future<ProviderContainer> container({
      required String language,
      required Future<StrongsMeaningsData?> Function() meanings,
    }) async {
      SharedPreferences.setMockInitialValues({'languageCode': language});
      final c = ProviderContainer(
        overrides: [
          strongsEntryProvider(id).overrideWith((ref) async => english),
          strongsMeaningsProvider(language).overrideWith((ref) => meanings()),
        ],
      );
      addTearDown(c.dispose);
      await c.read(languageProvider.notifier).setLanguage(language);
      return c;
    }

    test(
      'English until the meanings are ready, then the reader\'s language',
      () async {
        final data = StrongsMeaningsData.decode(_gzip(_ubs));
        final c = await container(language: 'es', meanings: () async => data);
        c.listen(strongsLocalEntryProvider(id), (_, _) {});
        await c.read(strongsEntryProvider(id).future);
        await c.read(strongsMeaningsProvider('es').future);
        final local = c.read(strongsLocalEntryProvider(id)).value!;
        expect(local.gloss, 'principio');
      },
    );

    test('offline (the download fails) the English entry stays', () async {
      final c = await container(
        language: 'es',
        meanings: () async => throw Exception('offline'),
      );
      c.listen(strongsLocalEntryProvider(id), (_, _) {});
      await c.read(strongsEntryProvider(id).future);
      await Future<void>.delayed(Duration.zero);
      final local = c.read(strongsLocalEntryProvider(id));
      expect(local.hasError, isFalse);
      expect(local.value, english);
    });
  });
}
