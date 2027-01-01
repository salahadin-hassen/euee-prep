import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/practice/presentation/practice_launcher.dart';
import 'package:euee_prep/features/practice/presentation/session_summary_screen.dart';
import 'package:euee_prep/features/progress/data/study_store.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/progress/domain/models/exam_result.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Decision 066: a corrected paper never mis-marks an answer given before it,
/// and a timed exam's result never changes.
typedef _Q = ({String prompt, List<String> choices, int right});

const _original = <_Q>[
  (
    prompt: 'Capital of Ethiopia?',
    choices: ['Gondar', 'Addis Ababa', 'Axum', 'Harar'],
    right: 1
  ),
  (prompt: 'Two plus two?', choices: ['3', '4', '5', '6'], right: 1),
];

void main() {
  late db.AppDatabase database;
  late ProviderContainer container;
  late StudyStore store;

  setUp(() async {
    database = db.AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    store = container.read(studyStoreProvider);
    await database
        .customStatement("INSERT INTO streams VALUES (1, 'natural_science')");
    await database.customStatement(
        "INSERT INTO subjects VALUES (1, 1, 'geo', 'Geography')");
    await database.setSetting('preferred_stream_id', '1');
  });
  tearDown(() async {
    container.dispose();
    await database.close();
  });

  /// Version [n] of the paper: exam n, questions n1, n2, …
  Future<void> install(int n, List<_Q> questions) async {
    final id = 'geo-2016#1.0.$n';
    await database.customStatement(
        "INSERT INTO content_packs VALUES ('$id', 'geo-2016', 1, '1.0.$n', '3', "
        "'now', 'x', '1.0.0', 'now')");
    await database.customStatement(
        'INSERT INTO exams (id, source_pack_id, pack_local_id, subject_id, '
        "exam_year_ec) VALUES ($n, '$id', 'paper', 1, 2016)");
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      await database.into(database.questions).insert(
            db.QuestionsCompanion.insert(
              id: Value(n * 10 + i + 1),
              sourcePackId: id,
              packLocalId: 'q${i + 1}',
              prompt: q.prompt,
              choicesJson: jsonEncode(q.choices),
              correctChoiceIndex: q.right,
            ),
          );
      await database.customStatement(
          'INSERT INTO exam_questions VALUES ($n, ${n * 10 + i + 1}, $i)');
    }
    container.read(studyRevisionProvider.notifier).state++;
  }

  Attempt answer(int question, int choice, bool correct,
          {int exam = 1, String mode = 'practice'}) =>
      Attempt(
        id: 0,
        questionId: question,
        selectedChoiceIndex: choice,
        isCorrect: correct,
        attemptedAt: DateTime.now().toUtc().toIso8601String(),
        mode: mode,
        subjectId: 1,
        examId: exam,
      );

  Future<void> record(List<Attempt> answers,
          {int? newRunOf, ExamResult? result}) =>
      store.recordAnswers(container.read(attemptRepositoryProvider), answers,
          newRunOf: newRunOf, examResult: result);

  Future<PaperProgress> paper() async {
    container.read(studyRevisionProvider.notifier).state++;
    final sub = container.listen(studyOverviewProvider(1), (_, __) {});
    final overview = await container.read(studyOverviewProvider(1).future);
    sub.close();
    return overview.papers.single;
  }

  Map<int, (int, bool)> marks(PaperProgress p) => {
        for (final e in p.answers.entries)
          e.key: (e.value.selectedChoiceIndex, e.value.isCorrect),
      };

  group('after a correction', () {
    setUp(() async {
      await install(1, _original);
      await record([answer(11, 1, true), answer(12, 0, false)]);
    });

    test('of nothing the student sees, answers stay as they were', () async {
      await install(2, _original);
      expect(marks(await paper()), {21: (1, true), 22: (0, false)});
    });

    test('of the order of the options, the same option stays chosen', () async {
      await install(2, [
        (
          prompt: _original[0].prompt,
          choices: ['Addis Ababa', 'Gondar', 'Axum', 'Harar'],
          right: 0
        ),
        _original[1],
      ]);
      expect(marks(await paper()), {21: (0, true), 22: (0, false)});
    });

    test('of the answer key, earlier answers are marked again', () async {
      await install(2, [
        _original[0],
        (prompt: _original[1].prompt, choices: _original[1].choices, right: 0),
      ]);
      expect(marks(await paper()), {21: (1, true), 22: (0, true)});
      final overview = await container.read(studyOverviewProvider(1).future);
      expect(overview.mistakeQuestionIds, isEmpty);
    });

    test('to another question, the old answer no longer counts', () async {
      await install(2, [
        (
          prompt: 'Capital of Kenya?',
          choices: ['Gondar', 'Nairobi', 'Axum', 'Harar'],
          right: 1
        ),
        _original[1],
      ]);
      final p = await paper();
      expect(marks(p), {22: (0, false)});
      expect(p.nextIndex, 0);
      expect(await database.select(database.attempts).get(), hasLength(2));
    });

    test('that drops the chosen option, the question is open again', () async {
      await install(2, [
        _original[0],
        (
          prompt: _original[1].prompt,
          choices: ['three', '4', '5', '6'],
          right: 1
        ),
      ]);
      expect(marks(await paper()), {21: (1, true)});
    });

    test('of spacing only, nothing changes', () async {
      await install(2, [
        (
          prompt: ' Capital  of Ethiopia?\n',
          choices: _original[0].choices,
          right: 1
        ),
        _original[1],
      ]);
      expect(marks(await paper()), {21: (1, true), 22: (0, false)});
    });

    test('an unfinished exam keeps its chosen options, not their places',
        () async {
      await store.setExamDraft(ExamDraft(
        examId: 1,
        startedAt: DateTime.now(),
        deadline: DateTime.now().add(const Duration(hours: 1)),
        currentIndex: 0,
        answers: const {11: 1, 12: 1},
        flaggedQuestionIds: const {12},
      ));
      await install(2, [
        (
          prompt: _original[0].prompt,
          choices: ['Addis Ababa', 'Gondar', 'Axum', 'Harar'],
          right: 0
        ),
        (prompt: 'Two plus three?', choices: _original[1].choices, right: 2),
      ]);
      final draft = (await container.read(examDraftProvider.future))!;
      expect(draft.examId, 2);
      expect(draft.answers, {21: 0});
      expect(draft.flaggedQuestionIds, {22});
    });

    test('and another one, both are followed', () async {
      await install(2, _original);
      await record([answer(22, 1, true, exam: 2)]);
      await install(3, [
        (
          prompt: _original[0].prompt,
          choices: ['Harar', 'Gondar', 'Axum', 'Addis Ababa'],
          right: 3
        ),
        _original[1],
      ]);
      expect(marks(await paper()), {31: (3, true), 32: (1, true)});
    });
  });

  test('a paper started again stays so through two updates', () async {
    await install(1, _original);
    await record([answer(11, 1, true), answer(12, 1, true)]);
    await install(2, _original);
    await record([answer(21, 0, false, exam: 2)], newRunOf: 2);
    expect(marks(await paper()), {21: (0, false)});
    await install(3, _original);
    expect(marks(await paper()), {31: (0, false)});
  });

  test('a paper started again under two versions shows only the last run',
      () async {
    await install(1, _original);
    await record([answer(11, 1, true), answer(12, 1, true)], newRunOf: 1);
    await install(2, _original);
    await record([answer(21, 0, false, exam: 2)], newRunOf: 2);
    expect(marks(await paper()), {21: (0, false)});
  });

  group('a timed exam handed in', () {
    const result = ExamResult(
      examId: 1,
      handedInAt: '2026-05-01T09:00:00Z',
      answers: {11: 0},
      correct: 0,
      total: 2,
      secondsUsed: 600,
    );
    setUp(() async {
      await install(1, _original);
      await record([answer(11, 0, false, mode: 'simulation')],
          newRunOf: 1, result: result);
    });

    test('is finished and scored, blank questions included', () async {
      final p = await paper();
      expect(p.isFinished, isTrue);
      expect(p.isInProgress, isFalse);
      expect((p.correct, p.total), (0, 2));
    });

    test('keeps its result when its mistakes are practised', () async {
      await record([answer(11, 1, true), answer(12, 1, true)]);
      final p = await paper();
      expect(p.isHandedIn, isFalse);
      expect(p.correct, 2, reason: 'practice has its own score');
      expect((p.lastExam!.correct, p.lastExam!.total), (0, 2));
    });

    test('keeps its result when the paper is corrected', () async {
      await install(2, [
        (prompt: _original[0].prompt, choices: _original[0].choices, right: 0),
        _original[1],
      ]);
      expect((await paper()).lastExam!.correct, 0);
    });

    test('handed in blank is on the list with nothing right', () async {
      await record(const [],
          newRunOf: 1,
          result: const ExamResult(
              examId: 1,
              handedInAt: '2026-05-02T09:00:00Z',
              answers: {},
              correct: 0,
              total: 2,
              secondsUsed: 5));
      container.read(studyRevisionProvider.notifier).state++;
      final sub = container.listen(studyOverviewProvider(1), (_, __) {});
      final overview = await container.read(studyOverviewProvider(1).future);
      sub.close();
      expect(overview.recentPapers.single.isFinished, isTrue);
      expect(overview.paperToContinue, isNull);
    });

    testWidgets('opens as it was, on the version it was taken on',
        (tester) async {
      await install(2, [
        (prompt: _original[0].prompt, choices: _original[0].choices, right: 0),
        _original[1],
      ]);
      final p = await paper();
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => openExamResult(context, ref, p),
              child: const Text('go'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionSummaryScreen), findsOneWidget);
      expect(find.text('0 of 2 correct'), findsOneWidget);
      expect(find.text('1 not answered'), findsOneWidget);
      expect(find.textContaining('10:00'), findsOneWidget);
    });
  });
}
