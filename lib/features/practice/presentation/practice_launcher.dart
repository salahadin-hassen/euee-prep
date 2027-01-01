import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../account/presentation/unlock_screen.dart';
import '../../content/domain/models/exam.dart';
import '../../entitlements/domain/services/paper_access_policy.dart';
import '../../progress/data/study_store.dart';
import '../../progress/domain/models/exam_result.dart';
import '../../progress/domain/models/study_overview.dart';
import '../../subjects/domain/models/subject.dart';
import 'models/practice_models.dart';
import 'models/question_mapper.dart';
import 'practice_screen.dart';
import 'session_summary_screen.dart';

/// Ids of downloaded papers this phone may not open now: paid papers while
/// the signed-in account has no lifetime unlock (Decision 046). Every way
/// into a paper's questions goes through here, not only the paper list.
Future<Set<int>> lockedExamIds(WidgetRef ref, Iterable<Exam> exams) async {
  final tiers = await readInstalledPaperAccess(ref.read(databaseProvider));
  final hasAccess =
      await ref.read(accountRepositoryProvider).hasLifetimeAccess();
  return {
    for (final exam in exams)
      if (!PaperAccessPolicy.canOpen(
        tiers[packIdOf(exam.sourcePackId) ?? exam.sourcePackId],
        hasLifetimeAccess: hasAccess,
      ))
        exam.id,
  };
}

/// False, after offering the unlock, when [exam] is locked.
Future<bool> _mayOpen(BuildContext context, WidgetRef ref, Exam exam) async {
  if ((await lockedExamIds(ref, [exam])).isEmpty) return true;
  if (context.mounted) await openLifetimeUnlock(context);
  return false;
}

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
  if (!await _mayOpen(context, ref, paper.exam)) return;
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
  if (!await _mayOpen(context, ref, exam)) return;
  if (draft == null) {
    if (!context.mounted) return;
    final (start, unfinished) = await _askAboutUnfinished(context, ref, exam);
    if (!start) return;
    draft = unfinished;
  }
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

/// Opening an exam replaces the one that was interrupted, so the student
/// decides first. Returns whether to open one, and the draft to carry on with.
Future<(bool, ExamDraft?)> _askAboutUnfinished(
  BuildContext context,
  WidgetRef ref,
  Exam exam,
) async {
  // Read anew: the exam may have been left a moment ago.
  final draft = await ref.refresh(examDraftProvider.future);
  if (draft == null || draft.answers.isEmpty) return (true, null);
  final other = draft.examId == exam.id
      ? null
      : await _paperName(ref, draft.examId) ?? 'another paper';
  if (!context.mounted) return (false, null);

  final isOver = !draft.deadline.isAfter(clock.now());
  final count = draft.answers.length;
  final answers = count == 1 ? '1 answer' : '$count answers';
  final choice = await showDialog<_Unfinished>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('You have an unfinished exam'),
      content: Text(
        other != null
            ? 'Your exam on $other has $answers and was not handed in. '
                'Starting this one deletes them. To keep them, go back and '
                'open it from Home.'
            : isOver
                ? 'Time ran out while the app was closed. Your $answers can '
                    'still be handed in.'
                : 'Your $answers are kept, and the clock is still running.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Unfinished.replace),
          child: Text(other != null ? 'Start this one' : 'Start again'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context)
              .pop(other != null ? _Unfinished.keep : _Unfinished.resume),
          child: Text(
            other != null
                ? 'Go back'
                : isOver
                    ? 'Hand in'
                    : 'Carry on',
          ),
        ),
      ],
    ),
  );
  return switch (choice) {
    null || _Unfinished.keep => (false, null),
    _Unfinished.replace => (true, null),
    _Unfinished.resume => (true, draft),
  };
}

enum _Unfinished { keep, replace, resume }

Future<String?> _paperName(WidgetRef ref, int examId) async {
  final exams = await ref.read(examRepositoryProvider).getAll();
  final exam = exams.where((e) => e.id == examId).firstOrNull;
  if (exam == null) return null;
  final streamId = await ref.read(preferredStreamIdProvider.future);
  if (streamId == null) return null;
  final subjects = await ref.read(subjectsByStreamProvider(streamId).future);
  final subject = subjects.where((s) => s.id == exam.subjectId).firstOrNull;
  return subject == null ? null : '${subject.title} ${exam.examYearEc}';
}

/// The student's progress as it is now. Screens opened a while ago hold the
/// numbers from then: [seen], also used while the new ones can't be read.
Future<StudyOverview> currentOverview(
  WidgetRef ref,
  StudyOverview seen,
) async {
  try {
    final streamId = await ref.read(preferredStreamIdProvider.future);
    if (streamId == null) return seen;
    return await ref.read(studyOverviewProvider(streamId).future);
  } catch (_) {
    return seen;
  }
}

/// Opens the results of a paper's current run.
Future<void> openPaperResults(
  BuildContext context,
  WidgetRef ref,
  PaperProgress paper,
) async {
  // Untouched since the exam: that result, as it was handed in.
  if (paper.isHandedIn) return openExamResult(context, ref, paper);
  if (!await _mayOpen(context, ref, paper.exam)) return;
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

/// Opens the last timed exam on [paper] as it was handed in, on the version of
/// the paper it was taken on.
Future<void> openExamResult(
  BuildContext context,
  WidgetRef ref,
  PaperProgress paper,
) async {
  final ExamResult? result = paper.lastExam;
  if (result == null || !await _mayOpen(context, ref, paper.exam)) return;
  final exams = await ref.read(examRepositoryProvider).getAll();
  final exam = exams.where((e) => e.id == result.examId).firstOrNull;
  if (exam == null) return;
  final questions = await _loadPaper(ref, exam, paper.subject.title);
  if (questions.isEmpty || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SessionSummaryScreen(
        title: '${paper.subject.title} ${exam.examYearEc}',
        questions: questions,
        states: [
          for (final q in questions)
            QuestionAttemptState(
              selectedIndex: result.answers[q.dbQuestionId],
              isSubmitted: result.answers.containsKey(q.dbQuestionId),
            ),
        ],
        totalTimeSeconds: result.secondsUsed,
      ),
    ),
  );
}

/// Questions picked from several papers, in the order of [questionIds].
/// Any whose paper is no longer on the phone, or is locked, are left out.
Future<List<QuestionUiModel>> loadQuestionSet(
  WidgetRef ref,
  List<int> questionIds,
  StudyOverview overview,
) async {
  final locked = await lockedExamIds(ref, overview.papers.map((p) => p.exam));
  final paperByQuestion = {
    for (final paper in overview.papers)
      if (!locked.contains(paper.exam.id))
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

/// Practises the most recent mistakes again, all of them or one [subject]'s.
/// A question leaves the list once it is answered right.
Future<void> openMistakes(
  BuildContext context,
  WidgetRef ref,
  StudyOverview overview, {
  Subject? subject,
}) async {
  final ids = subject == null
      ? overview.mistakeQuestionIds
      : overview.mistakesBySubject[subject.id] ?? const <int>[];
  if (ids.isEmpty) return;
  // Locked papers keep their mistakes, but only open ones fill the session.
  final locked = await lockedExamIds(ref, overview.papers.map((p) => p.exam));
  final open = {
    for (final paper in overview.papers)
      if (!locked.contains(paper.exam.id)) ...paper.exam.questionIds,
  };
  final questions = await loadQuestionSet(
    ref,
    ids.where(open.contains).take(mistakesPerSession).toList(),
    overview,
  );
  if (!context.mounted) return;
  if (questions.isEmpty) return openLifetimeUnlock(context);
  await openQuestions(
    context,
    questions,
    title: subject == null ? 'Your mistakes' : '${subject.title} mistakes',
  );
}

/// Practises one textbook unit: from the first question without an answer, or
/// afresh once all of them have one.
Future<void> openUnitPractice(
  BuildContext context,
  WidgetRef ref,
  StudyOverview overview, {
  required List<int> questionIds,
  required String title,
}) async {
  final now = await currentOverview(ref, overview);
  final questions = await loadQuestionSet(ref, questionIds, now);
  if (!context.mounted) return;
  if (questions.isEmpty) return openLifetimeUnlock(context);

  final answers = now.latestAnswers;
  final next =
      questions.indexWhere((q) => !answers.containsKey(q.dbQuestionId));
  await openQuestions(
    context,
    questions,
    title: title,
    initialIndex: next < 0 ? 0 : next,
    initialStates: next < 0
        ? null
        : [
            for (final q in questions)
              QuestionAttemptState(
                selectedIndex: answers[q.dbQuestionId]?.selectedChoiceIndex,
                isSubmitted: answers.containsKey(q.dbQuestionId),
              ),
          ],
  );
}

Future<void> openQuestions(
  BuildContext context,
  List<QuestionUiModel> questions, {
  required String title,
  List<QuestionAttemptState>? initialStates,
  int initialIndex = 0,
}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          mode: PracticeMode.practice,
          questions: questions,
          title: title,
          initialStates: initialStates,
          initialIndex: initialIndex,
        ),
      ),
    );
