import 'dart:io';

import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/subjects/domain/services/subject_catalog.dart';
import 'package:euee_prep/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a fresh install gets all 12 subjects, once', (tester) async {
    final database = db.AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const EueePrepApp(),
      ),
    );
    await tester.pumpAndSettle();

    final subjects = container.read(subjectRepositoryProvider);
    expect(await subjects.getByStreamId(1), hasLength(6));
    expect(await subjects.getByStreamId(2), hasLength(6));

    await SubjectCatalog.ensureSeeded(
      container.read(streamRepositoryProvider),
      subjects,
    );
    expect(await subjects.getAll(), hasLength(12));

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await database.close();
  });

  test('titles, slugs and times line up with Content Studio', () {
    final studio = File('content-studio/lib/subjects.ts').readAsStringSync();
    for (final subjects in SubjectCatalog.byStream.values) {
      for (final entry in subjects.entries) {
        expect(studio, contains('"${entry.value}"'));
        final slug = entry.value
            .toLowerCase()
            .replaceAll(RegExp('[^a-z0-9]+'), '-')
            .replaceAll(RegExp(r'^-|-$'), '');
        expect(entry.key, slug);
        expect(SubjectCatalog.officialDurationSeconds(slug), isNotNull);
      }
    }
  });
}
