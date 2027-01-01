import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    // In-memory connection per 07_CODING_STANDARDS.md: no test should hit
    // a real file-backed SQLite database.
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('database opens and reports the expected schema version', () async {
    // Executing any query forces the connection (and migration) to run.
    await database.customSelect('SELECT 1').get();

    expect(database.schemaVersion, 15);
  });

  test('a first launch that was cut off half way is finished at the next',
      () async {
    final folder = await Directory.systemTemp.createTemp('half_db');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/app.sqlite');

    // What an app killed after creating the tables leaves: no version yet.
    final first = AppDatabase.forTesting(NativeDatabase(file));
    await first.customStatement('PRAGMA user_version = 0');
    await first.close();

    final second = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(second.close);
    await second.setSetting('k', 'v');
    expect(await second.getSetting('k'), 'v');
    final version =
        await second.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, second.schemaVersion);
    final indexes = await second.customSelect(
        "SELECT name FROM sqlite_master WHERE type='index' AND name LIKE 'idx_%'").get();
    expect(indexes, isNotEmpty);
  });

  test('database defines the current foundation tables', () {
    final tableNames =
        database.allTables.map((table) => table.actualTableName).toSet();

    expect(tableNames, {
      'grades',
      'streams',
      'subjects',
      'content_packs',
      'chapters',
      'topics',
      'questions',
      'question_topics',
      'exams',
      'exam_questions',
      'resources',
      'attempts',
      'install_identities',
      'entitlements',
      'payment_requests',
      'settings',
      'pack_access_tiers',
      'account_sessions',
      'account_entitlements',
      'device_keys',
      'exam_results',
      'question_links',
    });
  });
}
