import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/practice/presentation/models/practice_models.dart';
import 'package:euee_prep/features/practice/presentation/practice_screen.dart';
import 'package:euee_prep/features/progress/data/study_store.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/progress/domain/repositories/attempt_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/seed_exam.dart';

class _Attempts implements AttemptRepository {
  final inserted = <Attempt>[];

  @override
  Future<Attempt> insert(Attempt attempt) async {
    inserted.add(attempt);
    return attempt;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

QuestionUiModel _question(int n, {String? passage}) => QuestionUiModel(
      dbQuestionId: n,
      questionId: 'q$n',
      topicIds: const [],
      prompt: passage == null ? 'Ask $n' : '$passage\n\nQuestion: Ask $n',
      options: ['a$n', 'b$n', 'c$n', 'd$n'],
      correctIndex: 1,
      explanation: 'Because $n',
    );

void main() {
  late _Attempts attempts;
  late db.AppDatabase database;
  late ProviderContainer container;

  setUp(() async {
    attempts = _Attempts();
    database = db.AppDatabase.forTesting(NativeDatabase.memory());
    await seedExam(database);
    container = ProviderContainer(
      overrides: [
        attemptRepositoryProvider.overrideWithValue(attempts),
        databaseProvider.overrideWithValue(database),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await database.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    PracticeMode mode = PracticeMode.practice,
    int count = 40,
    int initialIndex = 0,
    List<QuestionUiModel>? questions,
    ExamDraft? draft,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: PracticeScreen(
            mode: mode,
            questions: questions ??
                [for (var n = 1; n <= count; n++) _question(n)],
            title: 'Physics 2016',
            examId: 7,
            durationSeconds: 600,
            initialIndex: initialIndex,
            startsNewRun: true,
            draft: draft,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final mode in [PracticeMode.practice, PracticeMode.exam]) {
    testWidgets('${mode.name}: the whole paper scrolls from first to last',
        (tester) async {
      await pump(tester, mode: mode);
      // Two questions are on one page, not one screen each.
      expect(find.text('Ask 1'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Question 1 of 40,')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Ask 40'),
        600,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel(RegExp('Question 40 of 40,')), findsOneWidget);
    });
  }

  testWidgets('opens at a question in the middle and scrolls both ways',
      (tester) async {
    await pump(tester, initialIndex: 20);
    expect(find.bySemanticsLabel(RegExp('Question 21 of 40,')), findsOneWidget);
    expect(tester.getTopLeft(find.text('21')).dy, lessThan(170));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ask 20'), findsOneWidget);
  });

  testWidgets('the number grid jumps to any question', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Question navigator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('33'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Question 33 of 40,')), findsOneWidget);
    expect(find.text('Ask 33'), findsOneWidget);
  });

  testWidgets('a jump after scrolling lands on, and saves, the question picked',
      (tester) async {
    await pump(tester, mode: PracticeMode.exam);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
      await tester.pumpAndSettle();
    }
    expect(find.bySemanticsLabel(RegExp('Question 1 of 40,')), findsNothing);

    await tester.tap(find.byTooltip('Question navigator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('33'));
    await tester.pumpAndSettle();
    expect(find.text('Ask 33'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Question 33 of 40,')), findsOneWidget);
    final draft = await container.read(studyStoreProvider).examDraft();
    expect(draft!.currentIndex, 32);
  });

  testWidgets('practice shows the explanation in place and stores the answer',
      (tester) async {
    await pump(tester);
    expect(find.text('Check answer'), findsNothing);
    await tester.tap(find.text('a1'));
    await tester.pump();
    await tester.ensureVisible(find.text('Check answer'));
    await tester.tap(find.text('Check answer'));
    await tester.pumpAndSettle();

    // Why stays closed until the student asks for it.
    expect(find.text('Because 1'), findsNothing);
    await tester.tap(find.text('Explanation'));
    await tester.pumpAndSettle();
    expect(find.text('Because 1').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Explanation'));
    await tester.pumpAndSettle();
    expect(find.text('Because 1'), findsNothing);
    // The coloured rows say it on screen; a screen reader still hears it.
    expect(find.textContaining('The answer is'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Incorrect. The answer is B')),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Question 1 of 40, 1 answered')), findsOneWidget);
    expect(attempts.inserted.single.isCorrect, isFalse);
    expect(await container.read(studyStoreProvider).runStarts(), contains(7));
  });

  testWidgets('a question can be saved and removed again', (tester) async {
    await pump(tester, count: 1);
    await tester.tap(find.byTooltip('Save question'));
    await tester.pumpAndSettle();
    expect(await container.read(studyStoreProvider).savedQuestionIds(), [1]);
    await tester.tap(find.byTooltip('Remove from saved'));
    await tester.pumpAndSettle();
    expect(await container.read(studyStoreProvider).savedQuestionIds(), isEmpty);
  });

  testWidgets('a shared passage is printed once and can be read again',
      (tester) async {
    await pump(
      tester,
      questions: [
        _question(1, passage: 'Chimps are apes.'),
        _question(2, passage: 'Chimps are apes.'),
      ],
    );
    expect(find.text('Chimps are apes.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Read the passage again'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Read the passage again'));
    await tester.pumpAndSettle();
    expect(find.text('Chimps are apes.'), findsWidgets);
  });

  testWidgets('an interrupted exam comes back with its answers and its clock',
      (tester) async {
    await pump(tester, mode: PracticeMode.exam);
    await tester.tap(find.text('b1'));
    await tester.pump();
    await tester.tap(find.byTooltip('Flag for later').first);
    await tester.pump();
    final store = container.read(studyStoreProvider);
    final draft = await store.examDraft();
    expect(draft!.answers, {1: 1});
    expect(draft.flaggedQuestionIds, {1});

    // The app is closed and opened again.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, mode: PracticeMode.exam, draft: draft);
    expect(find.bySemanticsLabel(RegExp('Question 1 of 40, 1 answered')), findsOneWidget);
    expect(find.byTooltip('Remove flag'), findsOneWidget);

    await tester.tap(find.byTooltip('Hand in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hand in exam'));
    await tester.pumpAndSettle();
    expect(attempts.inserted, hasLength(1));
    expect(await store.examDraft(), isNull);
  });

  testWidgets('the question list filters blank and flagged questions',
      (tester) async {
    await pump(tester, mode: PracticeMode.exam, count: 5);
    await tester.tap(find.text('b1'));
    await tester.tap(find.byTooltip('Flag for later').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Question navigator'));
    await tester.pumpAndSettle();
    expect(find.text('Blank 4'), findsOneWidget);
    await tester.tap(find.text('Flagged 1'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('2')), findsNothing);
    await tester.tap(find.text('Blank 4'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: sheet, matching: find.text('1')), findsNothing);
    expect(find.descendant(of: sheet, matching: find.text('5')), findsOneWidget);
  });

  testWidgets('an exam answer can be cleared again', (tester) async {
    await pump(tester, mode: PracticeMode.exam, count: 5);
    expect(find.text('Clear answer'), findsNothing);
    await tester.tap(find.text('b1'));
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Question 1 of 5, 1 answered')), findsOneWidget);
    await tester.tap(find.text('Clear answer'));
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Question 1 of 5, 0 answered')), findsOneWidget);
    expect(find.text('Clear answer'), findsNothing);
  });
}
