import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' hide Subject, Exam;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/subjects/data/chapter_index_provider.dart';
import 'package:euee_prep/features/subjects/data/unit_note_provider.dart';
import 'package:euee_prep/features/subjects/domain/models/chapter_index.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/presentation/notes_screen.dart';

void main() {
  testWidgets('a note is found by subject, then grade and unit',
      (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          chapterIndexProvider.overrideWith(
            (ref) => ChapterIndex.fromJson(const {
              'units': {
                'chemistry': {
                  '11': ['Atoms'],
                  '12': ['Acids', 'Electricity'],
                },
              },
              'same_units': <String, dynamic>{},
              'papers': <String, dynamic>{},
            }),
          ),
          unitNoteKeysProvider
              .overrideWith((ref) => {'chemistry-12-1', 'chemistry-11-1'}),
          unitNoteProvider.overrideWith(
            (ref, key) => UnitNote(
              sections: [
                NoteSection('One', [NoteParagraph('Text of $key')]),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          home: NotesScreen(
            overview: StudyOverview.compute(
              subjects: const [
                Subject(
                  id: 1,
                  streamId: 1,
                  slug: 'chemistry',
                  title: 'Chemistry',
                ),
                Subject(
                  id: 2,
                  streamId: 1,
                  slug: 'english',
                  title: 'English',
                ),
              ],
              exams: const [],
              attempts: const [],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 notes'), findsOneWidget);
    expect(find.text('No notes yet'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('2 notes'), findsOneWidget);

    await tester.tap(find.text('Chemistry'));
    await tester.pumpAndSettle();
    expect(find.text('Atoms'), findsOneWidget);
    expect(find.text('Electricity'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Grade 12')).dy,
      lessThan(tester.getTopLeft(find.text('Grade 11')).dy),
    );

    await tester.tap(find.text('Acids'));
    await tester.pumpAndSettle();
    expect(find.text('Text of chemistry-12-1'), findsOneWidget);
    expect(find.textContaining('Practise'), findsNothing);

    double size() => tester.getSize(find.text('Text of chemistry-12-1')).height;
    final normal = size();
    await tester.tap(find.byTooltip('Text size'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Largest'));
    await tester.pumpAndSettle();
    expect(size(), greaterThan(normal));
    expect(await database.getSetting('note_text_scale'), '1.3');
  });
}
