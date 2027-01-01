import 'dart:io';

import 'package:drift/drift.dart' show TableInfo;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart';

/// The schema version each table arrived in.
const _since = {
  'grades': 2,
  'streams': 2,
  'subjects': 2,
  'content_packs': 3,
  'chapters': 4,
  'topics': 4,
  'questions': 5,
  'question_topics': 5,
  'exams': 6,
  'exam_questions': 6,
  'resources': 7,
  'attempts': 8,
  'install_identities': 9,
  'entitlements': 10,
  'payment_requests': 11,
  'settings': 12,
  'pack_access_tiers': 14,
  'account_sessions': 14,
  'account_entitlements': 14,
  'device_keys': 14,
  'exam_results': 15,
  'question_links': 15,
};

/// One row for each table a student's history lives in.
const _rows = {
  'streams': "INSERT INTO streams VALUES (1, 'natural_science')",
  'subjects': "INSERT INTO subjects VALUES (1, 1, 'biology', 'Biology')",
  'content_packs': "INSERT INTO content_packs VALUES ('bio#1.0.0', 'bio', 1, "
      "'1.0.0', '3', 'now', 'x', '1.0.0', 'now')",
  'questions': "INSERT INTO questions (id, source_pack_id, pack_local_id, prompt, "
      "choices_json, correct_choice_index) VALUES (1, 'bio#1.0.0', 'q1', 'P', '[]', 0)",
  'exams': "INSERT INTO exams (id, source_pack_id, pack_local_id, subject_id, "
      "exam_year_ec) VALUES (1, 'bio#1.0.0', 'paper', 1, 2016)",
  'exam_questions': 'INSERT INTO exam_questions VALUES (1, 1, 0)',
  'attempts':
      'INSERT INTO attempts (question_id, selected_choice_index, is_correct, '
          "attempted_at, exam_id) VALUES (1, 2, 0, '2026-01-01T00:00:00Z', 1)",
  'settings': "INSERT INTO settings VALUES ('preferred_stream_id', '1')",
};

void main() {
  late Directory dir;
  setUp(
      () async => dir = await Directory.systemTemp.createTemp('upgrade_test'));
  tearDown(() => dir.delete(recursive: true));

  AppDatabase open(int version) => AppDatabase.forTesting(
      NativeDatabase(File('${dir.path}/v$version.sqlite')));

  Future<Set<String>> names(AppDatabase db, String type) async => {
        for (final row in await db
            .customSelect("SELECT name FROM sqlite_master WHERE type = '$type' "
                "AND name NOT LIKE 'sqlite_%'")
            .get())
          row.read<String>('name'),
      };

  /// What a phone on [version] had: its tables, its rows, and no indexes when
  /// it had itself been upgraded.
  Future<void> makeOld(int version) async {
    final db = open(version);
    for (final e in _rows.entries) {
      if (_since[e.key]! <= version) await db.customStatement(e.value);
    }
    await db.customStatement('PRAGMA foreign_keys = OFF');
    for (final index in await names(db, 'index')) {
      await db.customStatement('DROP INDEX $index');
    }
    for (final e in _since.entries) {
      if (e.value > version) await db.customStatement('DROP TABLE ${e.key}');
    }
    await db.customStatement('PRAGMA user_version = $version');
    await db.close();
  }

  test('the list above names every table', () {
    final db = open(0);
    addTearDown(db.close);
    expect({for (final TableInfo t in db.allTables) t.actualTableName},
        _since.keys.toSet());
  });

  for (var version = 1; version < 15; version++) {
    test('a phone on schema $version keeps its rows and gets the rest',
        () async {
      await makeOld(version);
      final fresh = open(0);
      final db = open(version);
      expect(await names(db, 'table'), await names(fresh, 'table'));
      expect(
          await names(db, 'index'),
          containsAll((await names(fresh, 'index'))
              .where((n) => n.startsWith('idx_'))));
      for (final table in _rows.keys) {
        final n = await db
            .customSelect('SELECT COUNT(*) AS n FROM $table')
            .getSingle();
        expect(n.read<int>('n'), _since[table]! <= version ? 1 : 0,
            reason: table);
      }
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.read<int>('user_version'), 15);
      await db.close();
      await fresh.close();
    });
  }

  test('an install from before v13 gets its SAT subject back', () async {
    var db = open(12);
    await db.customStatement(
        "INSERT INTO streams VALUES (1, 'natural_science'), (2, 'social_science')");
    await db.customStatement("INSERT INTO subjects VALUES "
        "(1, 1, 'sat-aptitude', 'SAT (Aptitude)'), "
        "(2, 2, 'sat-aptitude', 'SAT (Aptitude)'), (3, 2, 'sat', 'SAT')");
    await db.customStatement('PRAGMA user_version = 12');
    await db.close();
    db = open(12);
    final rows =
        await db.customSelect('SELECT id, slug, title FROM subjects').get();
    expect({for (final r in rows) r.read<int>('id'): r.read<String>('slug')},
        {1: 'sat', 3: 'sat'});
    expect(rows.every((r) => r.read<String>('title') == 'SAT'), isTrue);
    await db.close();
  });

  test('an upgrade that stops half way leaves the old version as it was',
      () async {
    await makeOld(13);
    var db = open(13);
    // Something in the way of the last step.
    final file = File('${dir.path}/v13.sqlite');
    await db.close();
    await makeOldAgain(file);
    db = AppDatabase.forTesting(NativeDatabase(file));
    await expectLater(
        db.customSelect('SELECT 1').get(), throwsA(isA<Exception>()));
    await db.close();

    final raw = AppDatabase.forTesting(NativeDatabase(file, setup: (d) {
      expect(d.userVersion, 13);
      expect(d.select("SELECT 1 FROM sqlite_master WHERE name = 'device_keys'"),
          isEmpty);
      expect(d.select('SELECT * FROM attempts'), hasLength(1));
      d.execute('DROP VIEW exam_results');
    }));
    await raw.customSelect('SELECT * FROM exam_results').get();
    expect(
        await raw.customSelect('SELECT * FROM attempts').get(), hasLength(1));
    await raw.close();
  });
}

/// Back to schema 13, with a view named like a table the upgrade needs.
Future<void> makeOldAgain(File file) async {
  final db = AppDatabase.forTesting(NativeDatabase(file));
  await db.customStatement('PRAGMA foreign_keys = OFF');
  for (final e in _since.entries) {
    if (e.value > 13) await db.customStatement('DROP TABLE ${e.key}');
  }
  await db.customStatement('CREATE VIEW exam_results AS SELECT 1 AS id');
  await db.customStatement('PRAGMA user_version = 13');
  await db.close();
}
