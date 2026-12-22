import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart';

/// Upgrading the app must never lose a student's answers.
void main() {
  test('upgrading from schema 12 keeps answers and fixes the SAT slug',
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
    expect(version.read<int>('user_version'), 13);
    await db.close();
  });
}
