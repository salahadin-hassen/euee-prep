import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' hide Subject, Exam;
import 'package:euee_prep/core/design/widgets/access_marks.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/presentation/unlock_screen.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/subjects/data/chapter_index_provider.dart';
import 'package:euee_prep/features/subjects/data/note_store.dart';
import 'package:euee_prep/features/subjects/data/unit_note_provider.dart';
import 'package:euee_prep/features/subjects/domain/models/chapter_index.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/presentation/notes_screen.dart';

import '../exams/support/fakes.dart';

UnitNote _unit(int number, String title) => UnitNote(
      number: number,
      title: title,
      sections: [
        NoteSection('One', [NoteParagraph('Text of $title')]),
      ],
    );

/// Serves notes without files, which a widget test's clock would never read.
class _FakeStore implements NoteStore {
  SubjectNotes? onPhone;
  Object? error;
  int downloads = 0;

  @override
  Future<List<NotePack>> available() async => const [
        NotePack(subjectSlug: 'chemistry', version: '1.0.0', sizeBytes: 18424),
      ];

  @override
  Future<void> download(NotePack pack, {onProgress}) async {
    downloads++;
    if (error case final error?) throw error;
    onPhone = SubjectNotes({
      12: [_unit(1, 'Acids'), _unit(2, 'Electricity')],
    }, version: pack.version);
  }

  @override
  Future<SubjectNotes?> read(String subjectSlug) async => onPhone;
}

void main() {
  late AppDatabase database;
  late _FakeStore store;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    store = _FakeStore();
  });
  tearDown(() => database.close());

  Future<void> open(
    WidgetTester tester, {
    required bool hasAccess,
    Map<String, SubjectNotes> guides = const {},
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          networkClientProvider.overrideWithValue(FakeNetworkClient()),
          lifetimeAccessProvider.overrideWith((ref) => hasAccess),
          noteStoreProvider.overrideWithValue(store),
          chapterIndexProvider.overrideWith(
            (ref) => ChapterIndex.fromJson(const {
              'units': <String, dynamic>{},
              'same_units': <String, dynamic>{},
              'papers': <String, dynamic>{},
            }),
          ),
          sampleNotesProvider.overrideWith(
            (ref) => {
              ...guides,
              'chemistry': SubjectNotes({
                11: [_unit(1, 'Atoms')],
                12: [
                  _unit(1, 'Acids'),
                  const UnitNote(number: 2, title: 'Electricity'),
                ],
              }),
            },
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
    expect(
      find.text(hasAccess ? 'Grades 11 and 12' : '2 of 3 units free'),
      findsOneWidget,
    );
    if (guides.isNotEmpty) return;
    expect(find.text('No notes yet'), findsOneWidget);
    await tester.tap(find.text('Chemistry'));
    await tester.pumpAndSettle();
  }

  testWidgets('without the unlock, free units open and the rest offer it',
      (tester) async {
    // Even with a download left on the phone, as after a refund.
    store.onPhone = SubjectNotes({
      12: [_unit(1, 'Acids'), _unit(2, 'Electricity')],
    }, version: '1.0.0');
    await open(tester, hasAccess: false);
    expect(
      tester.getTopLeft(find.text('Grade 12')).dy,
      lessThan(tester.getTopLeft(find.text('Grade 11')).dy),
    );
    expect(find.byType(LockMark), findsOneWidget);
    expect(find.text('Download notes'), findsNothing);

    await tester.tap(find.text('Acids'));
    await tester.pumpAndSettle();
    expect(find.text('Text of Acids'), findsOneWidget);
    expect(find.textContaining('Practise'), findsNothing);

    // The next chapter is a paid one.
    await tester.tap(find.text('Next: Unit 2'));
    await tester.pumpAndSettle();
    expect(find.text('Text of Electricity'), findsNothing);
    await tester.tap(find.text('Electricity'));
    await tester.pumpAndSettle();
    expect(find.byType(UnlockScreen), findsOneWidget);
    expect(store.downloads, 0);
  });

  testWidgets('with the unlock, one download opens every unit', (tester) async {
    await open(tester, hasAccess: true);
    expect(find.textContaining('18 KB'), findsOneWidget);
    expect(find.byType(LockMark), findsNothing);

    store.error = NetworkRequestException(Uri());
    await tester.tap(find.text('Download notes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No connection'), findsOneWidget);

    store.error = null;
    await tester.tap(find.text('Download notes'));
    await tester.pumpAndSettle();
    expect(find.text('Download notes'), findsNothing);

    await tester.tap(find.text('Acids'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next: Unit 2'));
    await tester.pumpAndSettle();
    expect(find.text('Text of Electricity'), findsOneWidget);
    expect(find.textContaining('Next:'), findsNothing);

    // Back goes to the list, not through every chapter.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Grade 12'), findsOneWidget);
  });

  final guides = {
    'exam': SubjectNotes({
      SubjectNotes.guide: [_unit(1, 'At a glance'), _unit(2, 'The marks')],
    }),
    'english': SubjectNotes({
      SubjectNotes.guide: [
        _unit(1, 'Know the paper'),
        const UnitNote(number: 2, title: 'Tenses'),
      ],
    }),
  };

  testWidgets('a guide has parts, no grades, and part of it is paid',
      (tester) async {
    await open(tester, hasAccess: false, guides: guides);
    expect(find.text('1 of 2 parts free'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('1 part is locked'), findsOneWidget);
    expect(find.textContaining('Grade'), findsNothing);

    await tester.tap(find.text('Know the paper'));
    await tester.pumpAndSettle();
    expect(find.text('English, Part 1'), findsOneWidget);
    expect(find.text('Next: Part 2'), findsOneWidget);
  });

  for (final hasAccess in [false, true]) {
    testWidgets('the exam guide is free for everyone, unlock: $hasAccess',
        (tester) async {
      await open(tester, hasAccess: hasAccess, guides: guides);
      await tester.tap(find.text('Exam guide'));
      await tester.pumpAndSettle();
      expect(find.text('Unlock everything'), findsNothing);
      expect(find.textContaining('Get all'), findsNothing);

      await tester.tap(find.text('At a glance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: Part 2'));
      await tester.pumpAndSettle();
      expect(find.text('Text of The marks'), findsOneWidget);
    });
  }

  testWidgets('the text size is kept', (tester) async {
    await open(tester, hasAccess: false);
    await tester.tap(find.text('Acids'));
    await tester.pumpAndSettle();
    double size() => tester.getSize(find.text('Text of Acids')).height;
    final normal = size();
    await tester.tap(find.byTooltip('Text size'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Largest'));
    await tester.pumpAndSettle();
    expect(size(), greaterThan(normal));
    expect(await database.getSetting('note_text_scale'), '1.3');
  });
}
