import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/core/utilities/elapsed_clock.dart';
import 'package:euee_prep/features/practice/presentation/models/practice_models.dart';
import 'package:euee_prep/features/practice/presentation/practice_screen.dart';
import 'package:euee_prep/features/practice/presentation/session_summary_screen.dart';
import 'package:euee_prep/features/progress/data/study_store.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/progress/domain/repositories/attempt_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/seed_exam.dart';

/// The numbers a student is shown, and the moments that decide them.
class _Attempts implements AttemptRepository {
  final inserted = <Attempt>[];

  /// Set to keep storing until it completes.
  Completer<void>? gate;

  @override
  Future<Attempt> insert(Attempt attempt) async {
    await gate?.future;
    inserted.add(attempt);
    return attempt;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

QuestionUiModel _question(int n) => QuestionUiModel(
      dbQuestionId: n,
      questionId: 'q$n',
      topicIds: const [],
      prompt: 'Prompt $n',
      options: const ['one', 'two', 'three', 'four'],
      correctIndex: 1,
      explanation: 'Because $n',
    );

void main() {
  group('the results screen', () {
    Future<void> show(WidgetTester tester, List<int?> chosen) =>
        tester.pumpWidget(MaterialApp(
          home: SessionSummaryScreen(
            title: 'Physics 2016',
            questions: [for (var i = 1; i <= chosen.length; i++) _question(i)],
            states: [
              for (final c in chosen)
                QuestionAttemptState(selectedIndex: c, isSubmitted: c != null),
            ],
          ),
        ));

    testWidgets('counts right, wrong and blank apart, over the whole paper',
        (tester) async {
      await show(tester, [1, 0, 2, 1, null, null, null, 3]);
      expect(find.text('2 of 8 correct'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('2 correct'), findsOneWidget);
      expect(find.text('3 wrong'), findsOneWidget);
      expect(find.text('3 not answered'), findsOneWidget);
      expect(find.text('Practise the 6 you missed'), findsOneWidget);
    });

    testWidgets('gives nothing for a blank paper and all for a perfect one',
        (tester) async {
      await show(tester, [null, null]);
      expect(find.text('0 of 2 correct'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      await show(tester, [1, 1]);
      expect(find.text('2 of 2 correct'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
    });
  });

  group('a timed exam', () {
    late _Attempts attempts;
    late db.AppDatabase database;
    late StudyStore store;

    setUp(() async {
      attempts = _Attempts();
      database = db.AppDatabase.forTesting(NativeDatabase.memory());
      store = StudyStore(database);
      await seedExam(database);
    });
    tearDown(() => database.close());

    Future<void> open(WidgetTester tester, {ExamDraft? draft}) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          attemptRepositoryProvider.overrideWithValue(attempts),
          databaseProvider.overrideWithValue(database),
          elapsedClockProvider
              .overrideWithValue(() async => const Duration(hours: 1)),
        ],
        child: MaterialApp(
          home: PracticeScreen(
            mode: PracticeMode.exam,
            questions: [_question(1), _question(2)],
            title: 'Physics 2016',
            examId: 7,
            subjectId: 3,
            durationSeconds: 3600,
            startsNewRun: true,
            draft: draft,
          ),
        ),
      ));
      await tester.pump();
    }

    ExamDraft draft(Duration left) => ExamDraft(
          examId: 7,
          startedAt: clock.now().subtract(const Duration(minutes: 55)),
          deadline: clock.now().add(left),
          currentIndex: 0,
          answers: const {1: 1},
          flaggedQuestionIds: const {},
        );

    testWidgets('picked up again has only the time that was left',
        (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 5, 1, 9)), () async {
        await open(tester, draft: draft(const Duration(minutes: 5)));
        expect(find.text('05:00'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    });

    testWidgets('that ran out while the app was closed is handed in once',
        (tester) async {
      await open(tester, draft: draft(const Duration(minutes: -5)));
      await tester.pumpAndSettle();
      expect(find.byType(SessionSummaryScreen), findsOneWidget);
      expect(find.text('1 of 2 correct'), findsOneWidget);
      expect(attempts.inserted, hasLength(1));
      expect(await store.examDraft(), isNull);
    });

    testWidgets('handed in again while it is still being saved is stored once',
        (tester) async {
      await open(tester);
      await tester.tap(find.text('two').first);
      await tester.pump();
      attempts.gate = Completer();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('Hand in'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hand in exam'));
        await tester.pumpAndSettle();
      }
      attempts.gate!.complete();
      await tester.pumpAndSettle();
      expect(attempts.inserted, hasLength(1));
      expect(await store.examResults(), hasLength(1));
    });

    testWidgets('handed in blank still starts the paper over', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Hand in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hand in exam'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 2 correct'), findsOneWidget);
      expect(attempts.inserted, isEmpty);
      expect(await store.runStarts(), contains(7));
    });
  });
}
