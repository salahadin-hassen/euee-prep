import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart';

/// Upgrading the app must never lose a student's answers.
void main() {
  test('upgrading from schema 12 keeps answers, fixes the SAT slug and adds the unlock tables',
      () async {
    // A file, not memory: the upgrade only runs when the database reopens.
    final dir = await Directory.systemTemp.createTemp('migration_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.sqlite');
    AppDatabase open() => AppDatabase.forTesting(NativeDatabase(file));

    var db = open();
    await db.customStatement('PRAGMA foreign_keys = OFF');
    await db.customStatement(
      "INSERT INTO subjects (id, stream_id, slug, title) "
      "VALUES (7, 1, 'sat-aptitude', 'SAT Aptitude')",
    );
    for (var i = 1; i <= 3; i++) {
      await db.customStatement(
        'INSERT INTO attempts (question_id, selected_choice_index, is_correct, '
        "attempted_at) VALUES ($i, 0, ${i % 2}, '2026-01-0${i}T00:00:00Z')",
      );
    }
    // A real schema-12 install has none of the schema-14 tables.
    for (final table in const [
      'pack_access_tiers',
      'account_sessions',
      'account_entitlements',
      'device_keys',
    ]) {
      await db.customStatement('DROP TABLE $table');
    }
    await db.customStatement('PRAGMA user_version = 12');
    await db.close();

    db = open();
    final attempts =
        await db.customSelect('SELECT COUNT(*) AS n FROM attempts').getSingle();
    expect(attempts.read<int>('n'), 3);
    final subject = await db
        .customSelect('SELECT slug FROM subjects WHERE id = 7')
        .getSingle();
    expect(subject.read<String>('slug'), 'sat');
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 14);
    // Schema 14 adds the unlock tables, empty: no paper is locked on upgrade.
    final tiers = await db
        .customSelect('SELECT COUNT(*) AS n FROM pack_access_tiers')
        .getSingle();
    expect(tiers.read<int>('n'), 0);
    await db.customSelect('SELECT * FROM account_sessions').get();
    await db.customSelect('SELECT * FROM account_entitlements').get();
    await db.customSelect('SELECT * FROM device_keys').get();
    await db.close();
  });
}
