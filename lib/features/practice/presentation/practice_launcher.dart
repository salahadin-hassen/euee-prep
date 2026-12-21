import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../content/domain/models/exam.dart';
import '../../progress/data/study_store.dart';
import '../../progress/domain/models/study_overview.dart';
import 'models/practice_models.dart';
import 'models/question_mapper.dart';
import 'practice_screen.dart';
import 'session_summary_screen.dart';

/// A paper's questions in paper order.
Future<List<QuestionUiModel>> _loadPaper(
  WidgetRef ref,
  Exam exam,
  String subjectName,
) async {
  final rows =
      await ref.read(questionRepositoryProvider).getByIds(exam.questionIds);
  final byId = {for (final q in rows) q.id: q};
  return [
    for (final id in exam.questionIds)
      if (byId[id] != null)
        questionUiModelFrom(byId[id]!, exam: exam, subjectName: subjectName),
  ];
}

List<QuestionAttemptState> _statesOf(
  List<QuestionUiModel> questions,
  PaperProgress paper,
) =>
    [
      for (final q in questions)
        QuestionAttemptState(
          selectedIndex: paper.answers[q.dbQuestionId]?.selectedChoiceIndex,
          isSubmitted: paper.answers.containsKey(q.dbQuestionId),
        ),
    ];

/// Opens [paper] as a practice session: where the student left off, or from
/// question 1 with [startAgain].
Future<void> openPaperPractice(
  BuildContext context,
  WidgetRef ref,
  PaperProgress paper, {
  bool startAgain = false,
}) async {
  final questions = await _loadPaper(ref, paper.exam, paper.subject.title);
  if (questions.isEmpty || !context.mounted) return;

  final resume = !startAgain && paper.isInProgress;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PracticeScreen(
        mode: PracticeMode.practice,
        questions: questions,
        title: '${paper.subject.title} ${paper.exam.examYearEc}',
        examId: paper.exam.id,
        subjectId: paper.exam.subjectId,
        durationSeconds: paper.exam.durationSeconds,
        initialStates: resume ? _statesOf(questions, paper) : null,
        initialIndex: resume ? paper.nextIndex ?? 0 : 0,
        startsNewRun: !resume,
      ),
    ),
  );
}

/// Opens [exam] under exam conditions. [draft] picks up one that was
/// interrupted.
Future<void> openTimedExam(
  BuildContext context,
  WidgetRef ref, {
  required Exam exam,
  required String subjectName,
  ExamDraft? draft,
}) async {
  final questions = await _loadPaper(ref, exam, subjectName);
  if (questions.isEmpty || !context.mounted) return;

  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PracticeScreen(
        mode: PracticeMode.exam,
        questions: questions,
        title: '$subjectName ${exam.examYearEc}',
        examId: exam.id,
        subjectId: exam.subjectId,
        durationSeconds: exam.durationSeconds,
        draft: draft,
        startsNewRun: true,
      ),
    ),
  );
}

/// Opens the results of a paper's current run.
Future<void> openPaperResults(
  BuildContext context,
  WidgetRef ref,
  PaperProgress paper,
) async {
  final questions = await _loadPaper(ref, paper.exam, paper.subject.title);
  if (questions.isEmpty || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SessionSummaryScreen(
        title: '${paper.subject.title} ${paper.exam.examYearEc}',
        questions: questions,
        states: _statesOf(questions, paper),
      ),
    ),
  );
}

/// Questions picked from several papers, in the order of [questionIds].
/// Any whose paper is no longer on the phone are left out.
Future<List<QuestionUiModel>> loadQuestionSet(
  WidgetRef ref,
  List<int> questionIds,
  StudyOverview overview,
) async {
  final paperByQuestion = {
    for (final paper in overview.papers)
      for (final id in paper.exam.questionIds) id: paper,
  };
  final rows = await ref.read(questionRepositoryProvider).getByIds(questionIds);
  final byId = {for (final q in rows) q.id: q};
  return [
    for (final id in questionIds)
      if (byId[id] != null && paperByQuestion[id] != null)
        questionUiModelFrom(
          byId[id]!,
          exam: paperByQuestion[id]!.exam,
          subjectName: paperByQuestion[id]!.subject.title,
        ),
  ];
}

/// How many questions one mistakes session holds. Short enough to finish.
const mistakesPerSession = 20;

/// Practises the most recent mistakes again. A question leaves the list once
/// it is answered right.
Future<void> openMistakes(
  BuildContext context,
  WidgetRef ref,
  StudyOverview overview,
) async {
  final questions = await loadQuestionSet(
    ref,
    overview.mistakeQuestionIds.take(mistakesPerSession).toList(),
    overview,
  );
  if (questions.isEmpty || !context.mounted) return;
  await openQuestions(context, questions, title: 'Your mistakes');
}

Future<void> openQuestions(
  BuildContext context,
  List<QuestionUiModel> questions, {
  required String title,
}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          mode: PracticeMode.practice,
          questions: questions,
          title: title,
        ),
      ),
    );
