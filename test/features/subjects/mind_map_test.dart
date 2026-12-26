import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' hide Subject, Exam;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/presentation/unlock_screen.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/subjects/data/chapter_index_provider.dart';
import 'package:euee_prep/features/subjects/data/note_store.dart';
import 'package:euee_prep/features/subjects/data/unit_note_provider.dart';
import 'package:euee_prep/features/subjects/domain/models/chapter_index.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_map.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/presentation/mind_maps_screen.dart';
import 'package:euee_prep/features/subjects/presentation/widgets/mind_map_layout.dart';

MapTopic _topic(String title, int section) => MapTopic(
      title: title,
      text: 'About $title',
      section: section,
      asked: const {
        'biology-2016-natural_science': [1, 3],
      },
      facts: [
        for (final n in ['One', 'Two'])
          MapFact(
            cue: '$title $n',
            fact: 'fact of $title $n',
            text: 'Why $title $n',
            careful: n == 'One' ? 'Trap of $title' : null,
          ),
      ],
    );

final _notes = SubjectNotes({
  12: [
    UnitNote(
      number: 1,
      title: 'Cells',
      asked: 4,
      sections: [
        for (var i = 1; i <= 9; i++)
          NoteSection('Part $i', [NoteParagraph('Words $i. ' * 60)]),
      ],
      map: [_topic('Wall', 1), _topic('Nucleus', 8)],
    ),
    const UnitNote(number: 2, title: 'Energy', asked: 45),
  ],
});

void main() {
  late AppDatabase database;

  setUp(() => database = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          lifetimeAccessProvider.overrideWith((ref) => false),
          notePacksProvider.overrideWith((ref) => const <String, NotePack>{}),
          chapterIndexProvider.overrideWith(
            (ref) => ChapterIndex.fromJson(const {
              'units': <String, dynamic>{},
              'same_units': <String, dynamic>{},
              'papers': <String, dynamic>{},
            }),
          ),
          sampleNotesProvider.overrideWith((ref) => {'biology': _notes}),
        ],
        child: MaterialApp(
          home: MindMapsScreen(
            overview: StudyOverview.compute(
              subjects: const [
                Subject(id: 1, streamId: 1, slug: 'biology', title: 'Biology'),
                Subject(id: 2, streamId: 1, slug: 'physics', title: 'Physics'),
              ],
              exams: const [],
              attempts: const [],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No mind map yet'), findsOneWidget);
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('2 units, 49 past questions'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grade 12'));
    await tester.pumpAndSettle();
  }

  Finder box(String start) => find.bySemanticsLabel(RegExp('^$start'));
  Finder arrow(String name) => find.bySemanticsLabel(name);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('arrows open branches and boxes explain', (tester) async {
    await open(tester);
    expect(box('Cells, 4 past questions'), findsOneWidget);
    expect(box('Wall'), findsNothing);

    await tap(tester, arrow('Open Cells'));
    await tap(tester, arrow('Open Wall'));
    expect(box('Wall One, fact of Wall One'), findsOneWidget);
    expect(box('Nucleus One'), findsNothing);

    await tap(tester, box('Wall One'));
    expect(find.text('Why Wall One'), findsOneWidget);
    expect(find.text('Trap of Wall'), findsOneWidget);
    // None of the papers are on this phone.
    expect(find.textContaining('Practise'), findsNothing);
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();

    await tap(tester, arrow('Close Wall'));
    expect(box('Wall One'), findsNothing);

    // A box that is still closed opens too, and says what it is about.
    await tap(tester, box('Nucleus'));
    expect(find.text('About Nucleus'), findsOneWidget);
    await tap(tester, find.text('Read it in the note'));
    expect(find.text('Biology, Grade 12, Unit 1'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('8. Part 8')).dy,
      inInclusiveRange(0, 740),
    );
  });

  testWidgets('a locked unit offers the unlock', (tester) async {
    await open(tester);
    await tap(tester, box('Energy, 45 past questions, locked'));
    expect(find.byType(UnlockScreen), findsOneWidget);
  });

  testWidgets('open all, then close all', (tester) async {
    await open(tester);
    await tap(tester, find.text('Open all'));
    expect(box('Nucleus Two'), findsOneWidget);
    await tap(tester, find.text('Close all'));
    expect(box('Nucleus'), findsNothing);
  });

  testWidgets('a test hides the facts, keeps the marks and repeats the rest',
      (tester) async {
    await open(tester);
    await tap(tester, arrow('Open Cells'));
    await tap(tester, find.text('Test myself'));
    expect(find.text('Say it, then check. 1 of 4'), findsOneWidget);
    expect(box('Wall One, answer hidden'), findsOneWidget);
    expect(find.text('I knew it'), findsNothing);

    await tap(tester, find.text('Show the answer'));
    expect(box('Wall One, fact of Wall One'), findsOneWidget);
    expect(box('Wall Two, answer hidden'), findsOneWidget);
    await tap(tester, find.text('Not yet'));
    // Tapping the box is the other way to look.
    await tap(tester, box('Wall Two'));
    await tap(tester, find.text('I knew it'));
    expect(box('Nucleus One, answer hidden'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tap(tester, find.text('Show the answer'));
      await tap(tester, find.text('I knew it'));
    }
    expect(find.text('You knew 3 of 4'), findsOneWidget);
    expect(
      jsonDecode((await database.getSetting('mind_map_biology_12'))!),
      {
        '1/Wall/Wall One': false,
        '1/Wall/Wall Two': true,
        '1/Nucleus/Nucleus One': true,
        '1/Nucleus/Nucleus Two': true,
      },
    );

    await tap(tester, find.text('Go over it again'));
    expect(find.text('Say it, then check. 1 of 1'), findsOneWidget);
    // Back leaves the test, not the map.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Grade 12 mind map'), findsOneWidget);
    expect(box('Wall One, fact of Wall One, not yet known'), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('a small phone with large text', const Size(320, 640), 1.6),
    ('a phone on its side', const Size(740, 340), 1.0),
  ]) {
    testWidgets('fits $name', (tester) async {
      await open(tester, size: size, textScale: scale);
      await tap(tester, arrow('Open Cells'));
      await tap(tester, arrow('Open Wall'));
      expect(
        tester.getRect(box('Wall One')).left,
        inInclusiveRange(0, size.width),
      );
      await tap(tester, box('Wall One'));
      expect(find.text('Why Wall One'), findsOneWidget);
    });
  }

  testWidgets('turning the phone keeps the branch in view', (tester) async {
    await open(tester);
    await tap(tester, arrow('Open Cells'));
    tester.view.physicalSize = const Size(740, 360);
    await tester.pumpAndSettle();
    expect(
      (Offset.zero & const Size(740, 360))
          .contains(tester.getCenter(box('Wall'))),
      isTrue,
    );
  });

  testWidgets('a test on a low screen follows the question', (tester) async {
    const size = Size(640, 200);
    await open(tester, size: size);
    await tap(tester, arrow('Open Cells'));
    await tap(tester, find.text('Test myself'));
    await tap(tester, find.text('Show the answer'));
    await tap(tester, find.text('I knew it'));
    expect(
      (Offset.zero & size).contains(tester.getCenter(box('Wall Two'))),
      isTrue,
    );
  });

  test('a long word widens its box and is not cut', () {
    Size box(String title) => MindMapLayout.of(
          MapNode.grade(title, const []),
          open: const {},
          textScaler: TextScaler.noScaling,
        ).rects['']!.size;
    expect(box('Mathematics').height, box('Maths').height);
    expect(box('Mathematics').width, greaterThan(112));
  });

  test('no two boxes of a full map overlap', () {
    final root = MapNode.grade('Biology', _notes.grades[12]!);
    final layout = MindMapLayout.of(
      root,
      open: {for (final node in root.withDescendants) node.id},
      textScaler: TextScaler.noScaling,
    );
    final rects = layout.rects.values.toList();
    for (final (i, a) in rects.indexed) {
      for (final b in rects.skip(i + 1)) {
        expect(a.overlaps(b), isFalse, reason: '$a $b');
      }
    }
  });

  test('the maps in the app count the questions the chapter index counts', () {
    Map<String, dynamic> read(String path) =>
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final papers = read('assets/chapters/chapters.json')['papers'] as Map;
    var maps = 0;
    for (final file in Directory('assets/notes').listSync().cast<File>()) {
      final name = file.uri.pathSegments.last.split('.').first;
      final [slug, grade] = name.split('-');
      for (final unit in SubjectNotes.unitsFrom(read(file.path))) {
        if (unit.asked == null) continue;
        maps++;
        final code = '$grade-${unit.number}';
        final expected = {
          for (final MapEntry(key: pack as String, :value) in papers.entries)
            if (pack.startsWith('$slug-'))
              for (final (i, c) in (value as String).split(' ').indexed)
                if (c == code) '$pack ${i + 1}',
        };
        expect(unit.asked, expected.length, reason: '$name $code');
        // Paid units give away only how much is asked.
        expect(unit.map.isEmpty, unit.isLocked, reason: '$name $code');
        if (unit.isLocked) continue;
        expect(
          {
            for (final topic in unit.map)
              for (final MapEntry(:key, :value) in topic.asked.entries)
                for (final number in value) '$key $number',
          },
          expected,
          reason: '$name $code',
        );
        for (final topic in unit.map) {
          for (final section in [
            topic.section,
            for (final fact in topic.facts) fact.section ?? topic.section,
          ]) {
            expect(section, inInclusiveRange(1, unit.sections.length));
          }
        }
      }
    }
    expect(maps, greaterThanOrEqualTo(100));
  });
}
