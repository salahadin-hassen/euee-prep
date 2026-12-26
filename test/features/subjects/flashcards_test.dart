import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' hide Subject, Exam;
import 'package:euee_prep/core/design/subject_palette.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/presentation/unlock_screen.dart';
import 'package:euee_prep/features/content/domain/models/exam.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/subjects/data/chapter_index_provider.dart';
import 'package:euee_prep/features/subjects/data/note_store.dart';
import 'package:euee_prep/features/subjects/data/unit_note_provider.dart';
import 'package:euee_prep/features/subjects/domain/models/chapter_index.dart';
import 'package:euee_prep/features/subjects/domain/models/study_card.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_map.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/domain/services/card_deck.dart';
import 'package:euee_prep/features/subjects/presentation/flashcard_decks_screen.dart';
import 'package:euee_prep/features/subjects/presentation/widgets/flashcard.dart';

const _notes = SubjectNotes({
  12: [
    UnitNote(
      number: 1,
      title: 'Cells',
      asked: 2,
      cardCount: 2,
      sections: [
        NoteSection('Wall', [NoteParagraph('Words')]),
      ],
      map: [
        MapTopic(
          title: 'Wall',
          text: '',
          section: 1,
          facts: [],
          asked: {
            'p': [1, 2],
          },
        ),
      ],
      cards: [
        StudyCard(
          topic: 'Wall',
          question: 'What is it made of?',
          answer: 'Cellulose',
          text: 'A long sugar.',
          chain: ['Sugar', 'Chain', 'Wall'],
          careful: 'Not chitin.',
        ),
        StudyCard(
          topic: 'Wall',
          question: 'Who has none?',
          answer: 'Animals',
          text: 'Only skin.',
          mixups: [(wrong: 'Fungi', why: 'Theirs is chitin.')],
        ),
      ],
    ),
    UnitNote(number: 2, title: 'Energy', asked: 5, cardCount: 7),
  ],
});

const _guide = SubjectNotes({
  SubjectNotes.guide: [
    UnitNote(
      number: 1,
      title: 'Gaps',
      cardCount: 2,
      sections: [
        NoteSection('Method', [NoteParagraph('Words')]),
        NoteSection('Signals', [NoteParagraph('Words')]),
      ],
      cards: [
        StudyCard(
          topic: 'Signals',
          question: 'Since?',
          answer: 'Perfect',
          text: 'It goes up to now.',
        ),
        StudyCard(
          topic: 'Signals',
          question: 'Ago?',
          answer: 'Past',
          text: 'It is over.',
        ),
      ],
    ),
    UnitNote(number: 2, title: 'Tenses', cardCount: 7),
  ],
});

const _biology = Subject(id: 1, streamId: 1, slug: 'biology', title: 'Biology');

/// With [mistakes], also a paper "p" of questions 11 and 12.
StudyOverview _overview(List<int> mistakes) {
  final empty = StudyOverview.compute(
    subjects: const [
      _biology,
      Subject(id: 2, streamId: 1, slug: 'physics', title: 'Physics'),
    ],
    exams: const [],
    attempts: const [],
  );
  if (mistakes.isEmpty) return empty;
  return StudyOverview(
    subjects: empty.subjects,
    stats: empty.stats,
    papers: [
      PaperProgress(
        exam: Exam(
          id: 1,
          sourcePackId: 'p#1',
          packLocalId: 'p',
          subjectId: 1,
          examYearEc: 2017,
          questionIds: const [11, 12],
        ),
        subject: _biology,
        answers: const {},
      ),
    ],
    mistakeQuestionIds: mistakes,
    mistakesBySubject: {1: mistakes},
  );
}

void main() {
  late AppDatabase database;

  setUp(() => database = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    double textScale = 1,
    List<int> mistakes = const [],
    SubjectNotes notes = _notes,
  }) async {
    await tester.pumpWidget(const SizedBox());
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
              'papers': {'p': '12-1 12-1'},
            }),
          ),
          sampleNotesProvider.overrideWith((ref) => {'biology': notes}),
        ],
        child: MaterialApp(
          home: FlashcardSubjectsScreen(
            overview: _overview(mistakes),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No flashcards yet'), findsOneWidget);
    // The locked cards count too.
    expect(find.text('2 of 9 cards free'), findsOneWidget);
    await tester.ensureVisible(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('a round: turn, swipe, turn, finish', (tester) async {
    await open(tester);
    expect(find.text('2 cards for you'), findsOneWidget);
    expect(find.text('2 new, about 1 min'), findsOneWidget);
    await tap(tester, 'Start');

    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Asked 2 times'), findsOneWidget);
    expect(find.text('Cellulose'), findsNothing);
    // Not before the answer has been seen.
    await tester.drag(find.byType(Flashcard), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);

    await tester.tap(find.byType(Flashcard));
    await tester.pumpAndSettle();
    expect(find.text('Cellulose'), findsOneWidget);
    expect(find.text('Chain'), findsOneWidget);
    expect(find.text('Not chitin.'), findsOneWidget);
    // A short pull lets the card fall back.
    await tester.drag(find.byType(Flashcard).last, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(find.text('Cellulose'), findsOneWidget);
    await tester.drag(find.byType(Flashcard).last, const Offset(-250, 0));
    await tester.pumpAndSettle();

    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('Animals'), findsNothing);
    await tap(tester, 'Turn the card');
    expect(find.text('Animals'), findsOneWidget);
    expect(find.text('Easy to get wrong'), findsOneWidget);
    expect(find.text('Theirs is chitin.'), findsOneWidget);
    // Turning it back does not take away the way on.
    await tester.tap(find.byType(Flashcard));
    await tester.pumpAndSettle();
    expect(find.text('Animals'), findsNothing);
    await tap(tester, 'Next card');

    expect(find.text('2 cards done'), findsOneWidget);
    final tomorrow = dayOf(DateTime.now()) + 1;
    expect(
      jsonDecode((await database.getSetting('flashcards_biology'))!),
      {
        '12/1/What is it made of?': [tomorrow, 1],
        '12/1/Who has none?': [tomorrow, 1],
      },
    );
    await tap(tester, 'Read the note');
    expect(find.text('Biology, Grade 12, Unit 1'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'Done');
    expect(find.text('Done for today'), findsOneWidget);
    expect(find.text('2 of 2 cards seen'), findsOneWidget);
    // There is always another round for those who want one.
    await tap(tester, 'Go over them anyway');
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgets('topics come from the mistakes made in past papers',
      (tester) async {
    await open(tester);
    expect(find.text('Topics you get wrong in past papers'), findsOneWidget);
    await open(tester, mistakes: [12]);
    expect(
        find.text('2 cards on what you got wrong in papers'), findsOneWidget);
    await tap(tester, 'From your mistakes');
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgets('leaving early keeps what was done', (tester) async {
    await open(tester);
    await tap(tester, 'Start');
    await tap(tester, 'Turn the card');
    await tap(tester, 'Next card');
    await tester.tap(find.byTooltip('End the round'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 cards seen'), findsOneWidget);
    expect(find.text('1 card for you'), findsOneWidget);
  });

  testWidgets('a locked unit offers the unlock', (tester) async {
    await open(tester);
    await tap(tester, 'Grade 12');
    expect(find.text('7 cards'), findsOneWidget);
    await tap(tester, '2. Energy');
    expect(find.byType(UnlockScreen), findsOneWidget);
  });

  testWidgets('a guide lists its parts instead of grades', (tester) async {
    await open(tester, notes: _guide);
    expect(find.textContaining('Grade'), findsNothing);
    expect(find.text('From your mistakes'), findsNothing);
    expect(find.text('1 part is locked'), findsOneWidget);
    await tap(tester, '1. Gaps');
    expect(find.text('Signals'), findsOneWidget);
    await tap(tester, 'Turn the card');
    await tap(tester, 'Next card');
    await tap(tester, 'Turn the card');
    await tap(tester, 'Next card');
    await tap(tester, 'Read the note');
    expect(find.text('Biology, Part 1'), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('a small phone with large text', const Size(320, 568), 1.8),
    ('a phone on its side', const Size(740, 340), 1.0),
  ]) {
    testWidgets('fits $name', (tester) async {
      await open(tester, size: size, textScale: scale);
      await tap(tester, 'Start');
      await tap(tester, 'Turn the card');
      await tap(tester, 'Next card');
      await tap(tester, 'Turn the card');
      await tap(tester, 'Next card');
      expect(find.text('2 cards done'), findsOneWidget);
    });
  }

  test('white text on every card color is easy to read', () {
    for (final slug in [
      for (final path in SubjectPalette.pictures)
        path.split('/').last.split('.').first,
    ]) {
      final contrast =
          1.05 / (SubjectPalette.cardOf(slug).computeLuminance() + 0.05);
      expect(contrast, greaterThan(4.5), reason: slug);
    }
  });

  test('the cards in the app fit their topics, and paid ones stay out', () {
    var units = 0;
    for (final file in Directory('assets/notes').listSync().cast<File>()) {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final unit in SubjectNotes.unitsFrom(json)) {
        final name = '${file.path} ${unit.number}';
        expect(unit.cards.length, unit.isLocked ? 0 : unit.cardCount,
            reason: name);
        if (unit.cardCount == 0) continue;
        units++;
        if (unit.isLocked) continue;
        final deck = deckOf(SubjectNotes({
          9: [unit],
        }));
        expect(deck, hasLength(unit.cardCount), reason: name);
        expect({for (final c in deck) c.id}, hasLength(deck.length));
        expect(
          {for (final c in deck) c.topic.title},
          // A guide has no map, and not every section needs a card.
          unit.map.isEmpty
              ? everyElement(isIn([for (final s in unit.sections) s.title]))
              : {for (final t in unit.map) t.title},
          reason: name,
        );
      }
    }
    expect(units, greaterThanOrEqualTo(219));
  });
}
