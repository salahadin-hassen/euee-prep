import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/features/content/domain/models/content_pack_file.dart';
import 'package:euee_prep/features/content/domain/services/content_import_checksum.dart';
import 'package:euee_prep/features/content/domain/services/content_pack_validator.dart';

Map<String, dynamic> _fixture() => jsonDecode(
      File('test/features/content/fixtures/physics_euee_pack_v3.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;

List<String> _issues(Map<String, dynamic> json) => const ContentPackValidator()
    .validate(ContentPackFile.fromJson(json))
    .map((i) => i.message)
    .toList();

void main() {
  test('the fixture is valid', () {
    expect(_issues(_fixture()), isEmpty);
  });

  test('pack_version must be MAJOR.MINOR.PATCH', () {
    for (final bad in ['1.0', 'v1.0.0', '1.0.0-beta', 'latest']) {
      final json = _fixture()..['pack_version'] = bad;
      expect(_issues(json), contains(contains('MAJOR.MINOR.PATCH')),
          reason: bad);
    }
    final ok = _fixture()..['pack_version'] = '1.0.12';
    expect(_issues(ok), isEmpty);
  });

  test('two questions with the same number are rejected', () {
    final json = _fixture();
    final questions = json['questions'] as List;
    (questions[1] as Map)['number'] = (questions[0] as Map)['number'];
    expect(_issues(json), contains(startsWith('duplicate question number')));
  });

  test('an answer key outside the choices is rejected', () {
    final json = _fixture();
    ((json['questions'] as List)[0] as Map)['correct_choice_index'] = 9;
    expect(_issues(json), contains(contains('out of range')));
  });

  test('duplicate question ids are rejected', () {
    final json = _fixture();
    final questions = json['questions'] as List;
    (questions[1] as Map)['id'] = (questions[0] as Map)['id'];
    expect(_issues(json), contains(startsWith('duplicate question id')));
  });

  // Compatibility rule (docs/content-delivery-security.md §7): the checksum
  // is rebuilt from the fields this app knows, so new data must go in a
  // separate ZIP entry, never in the pack JSON.
  test('the checksum ignores fields this app does not know', () {
    final plain = ContentPackFile.fromJson(_fixture());
    final extended = ContentPackFile.fromJson(_fixture()
      ..['notice'] = 'x'
      ..['paper'] = <String, dynamic>{
        ...(_fixture()['paper'] as Map<String, dynamic>),
        'notice': 'x',
      });
    // Same checksum: the new fields are invisible to this app, so a pack
    // whose stored checksum covered them would fail to import here.
    expect(ContentChecksum.compute(extended), ContentChecksum.compute(plain));
    expect(ContentChecksum.compute(plain), plain.checksum);
  });
}
