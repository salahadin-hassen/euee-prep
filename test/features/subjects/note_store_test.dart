import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/security/content_protection.dart';
import 'package:euee_prep/features/subjects/data/note_store.dart';

import '../exams/support/fakes.dart';

const _pack =
    NotePack(subjectSlug: 'chemistry', version: '1.0.0', sizeBytes: 100);

List<int> _zip({
  String subject = 'chemistry',
  String version = '1.0.0',
  int format = 1,
  String text = 'Acids give protons',
}) =>
    zipWithFile(
      'notes.json',
      jsonEncode({
        'format': format,
        'subject': subject,
        'version': version,
        'grades': [
          {
            'grade': 12,
            'units': [
              {
                'unit': 1,
                'title': 'Acids',
                'intro': <Object>[],
                'sections': [
                  {
                    'title': 'One',
                    'blocks': [
                      {'text': text},
                    ],
                  },
                ],
              },
            ],
          },
        ],
      }),
    );

void main() {
  late AppDatabase database;
  late Directory root;
  late FakeNetworkClient network;
  late FakeKeyWrapper keys;

  NoteStore store({String? token = 'token-of-the-student'}) => NoteStore(
        network: network,
        baseUrl: 'https://studio.test/',
        protection: ContentProtection(database, keys),
        folder: () async => root,
        temporaryDirectory: () async => root,
        installId: () async => 'install-1',
        accessToken: () async => token,
      );

  File sealed() => File('${root.path}/notes/chemistry.sealed');

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('notes_test_');
    network = FakeNetworkClient(downloadBytes: _zip());
    keys = FakeKeyWrapper();
  });
  tearDown(() async {
    await database.close();
    await root.delete(recursive: true);
  });

  test('the list of downloads comes from the server', () async {
    network.catalogBody = jsonEncode({
      'notes': [
        {'subject_slug': 'chemistry', 'version': '1.0.0', 'size_bytes': 9},
      ],
    });
    final pack = (await store().available()).single;
    expect((pack.subjectSlug, pack.version, pack.sizeBytes),
        ('chemistry', '1.0.0', 9));
    expect('${network.stringRequests.single}', 'https://studio.test/api/notes');
  });

  test('a download is sealed on the phone and readable again', () async {
    await store().download(_pack);
    expect('${network.downloadRequests.single}',
        'https://studio.test/api/notes/chemistry/1.0.0/download');
    expect(network.downloadHeaders.single, {
      'X-Install-Id': 'install-1',
      'Authorization': 'Bearer token-of-the-student',
    });

    final stored = await sealed().readAsString();
    expect(stored, startsWith('enc1:'));
    expect(stored, isNot(contains('protons')));
    // Nothing readable is left behind either.
    expect(root.listSync().map((e) => e.path), ['${root.path}/notes']);
    expect(sealed().parent.listSync(), hasLength(1));

    // A new start of the app.
    final notes = await store().read('chemistry');
    expect(notes!.version, '1.0.0');
    expect(notes.unit(12, 1)!.title, 'Acids');
  });

  test('without a sign-in no authorization is sent', () async {
    await store(token: null).download(_pack);
    expect(network.downloadHeaders.single, {'X-Install-Id': 'install-1'});
  });

  test('a changed file, or one from another phone, counts as not downloaded',
      () async {
    await store().download(_pack);
    final good = await sealed().readAsString();
    await sealed().writeAsString(good.replaceRange(40, 41, '!'));
    expect(await store().read('chemistry'), isNull);
    await sealed()
        .writeAsString(good.replaceRange(40, 41, good[40] == 'A' ? 'B' : 'A'));
    expect(await store().read('chemistry'), isNull);

    await sealed().writeAsString(good);
    expect(await store().read('chemistry'), isNotNull);
    keys.lost = true;
    expect(await store().read('chemistry'), isNull);
  });

  test('notes of one subject cannot be passed off as another', () async {
    await store().download(_pack);
    await sealed().copy('${root.path}/notes/physics.sealed');
    expect(await store().read('physics'), isNull);
  });

  test('a failed update keeps the notes that were there', () async {
    await store().download(_pack);
    const next =
        NotePack(subjectSlug: 'chemistry', version: '1.1.0', sizeBytes: 100);

    for (final bad in [
      utf8.encode('not a zip'),
      zipWithFile('other.json', '{}'),
      _zip(subject: 'physics', version: '1.1.0'),
      _zip(version: '1.0.0'),
      _zip(version: '1.1.0', format: 2),
    ]) {
      network.downloadBytes = bad;
      await expectLater(store().download(next), throwsFormatException);
    }
    network.dropAfterBytes = 16;
    await expectLater(
        store().download(next), throwsA(isA<NetworkRequestException>()));
    network
      ..dropAfterBytes = null
      ..downloadError = HttpStatusException(Uri(), 403);
    await expectLater(
        store().download(next), throwsA(isA<HttpStatusException>()));

    expect((await store().read('chemistry'))!.version, '1.0.0');
    network
      ..downloadError = null
      ..downloadBytes = _zip(version: '1.1.0');
    await store().download(next);
    expect((await store().read('chemistry'))!.version, '1.1.0');
  });
}
