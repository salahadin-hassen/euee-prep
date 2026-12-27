import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' hide Subject, Exam;
import 'package:euee_prep/core/design/app_button.dart';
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

import 'support/shipped_notes.dart';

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
    await tester.ensureVisible(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('1 of 2 units free').last,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Grade 12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grade 12'));
    await tester.pumpAndSettle();
  }

  Finder box(String start) => find.bySemanticsLabel(RegExp('^$start'));
  Finder arrow(String name) => find.bySemanticsLabel(name);

  testWidgets('boxes and arrows can be tapped by accessibility services',
      (tester) async {
    await open(tester);
    final semantics = tester.ensureSemantics();
    for (final node in [box('Cells, 4 past questions'), arrow('Open Cells')]) {
      expect(tester.getSemantics(node), isSemantics(isButton: true, hasTapAction: true));
    }
    semantics.dispose();
  });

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

  testWidgets('the map has no buttons around it, and back leaves it',
      (tester) async {
    for (final size in const [Size(360, 740), Size(740, 340)]) {
      await open(tester, size: size);
      expect(find.byType(AppButton), findsNothing);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(box('Cells'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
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
    for (final MapEntry(key: name, value: units) in shippedUnits().entries) {
      final [slug, grade] = name.split('-');
      for (final unit in units) {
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
        if (hasTrial) {
          expect(
            unit.isMapLocked,
            unit.isLocked && !trialSubjects.contains(slug),
            reason: '$name $code',
          );
        }
        if (unit.isMapLocked) continue;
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
            if (unit.isLocked) continue;
            expect(section, inInclusiveRange(1, unit.sections.length));
          }
        }
      }
    }
    expect(maps, greaterThanOrEqualTo(199));
  });
}
