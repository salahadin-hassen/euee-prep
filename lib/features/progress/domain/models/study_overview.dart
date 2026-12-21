import '../../../content/domain/models/exam.dart';
import '../../../subjects/domain/models/subject.dart';
import 'attempt.dart';

/// Where one downloaded paper stands in its current run.
class PaperProgress {
  const PaperProgress({
    required this.exam,
    required this.subject,
    required this.answers,
    this.lastTouchedAt,
  });

  final Exam exam;
  final Subject subject;

  /// Latest answer to each question, by question id.
  final Map<int, Attempt> answers;
  final String? lastTouchedAt;

  int get total => exam.questionIds.length;
  int get answered => answers.length;
  int get correct => answers.values.where((a) => a.isCorrect).length;

  bool get isStarted => answered > 0;
  bool get isFinished => total > 0 && answered >= total;
  bool get isInProgress => isStarted && !isFinished;

  /// 0-based position of the first question without an answer, or null when
  /// every question has one.
  int? get nextIndex {
    final index = exam.questionIds.indexWhere((id) => !answers.containsKey(id));
    return index < 0 ? null : index;
  }
}

/// Real counts for one subject, across its downloaded papers.
class SubjectStats {
  const SubjectStats({
    required this.paperCount,
    required this.questionCount,
    required this.answeredCount,
    this.correctCount = 0,
  });

  static const empty =
      SubjectStats(paperCount: 0, questionCount: 0, answeredCount: 0);

  /// Downloaded papers.
  final int paperCount;
  final int questionCount;

  /// Questions answered at least once.
  final int answeredCount;

  /// Questions whose latest answer was right.
  final int correctCount;

  /// 0.0–1.0, or `null` when no questions are downloaded.
  double? get progress =>
      questionCount == 0 ? null : answeredCount / questionCount;

  /// 0.0–1.0, or `null` before the first answer.
  double? get accuracy =>
      answeredCount == 0 ? null : correctCount / answeredCount;
}

/// Everything Home, Subjects and Progress say about one stream, worked out
/// from the exam and attempt rows each time and never stored.
class StudyOverview {
  const StudyOverview({
    required this.subjects,
    required this.papers,
    required this.stats,
    required this.mistakeQuestionIds,
  });

  factory StudyOverview.compute({
    required List<Subject> subjects,
    required List<Exam> exams,
    required List<Attempt> attempts,
    Map<int, String> runStarts = const {},
  }) {
    final subjectById = {for (final s in subjects) s.id: s};
    final streamExams = latestVersions(exams)
        .where((e) => subjectById.containsKey(e.subjectId))
        .toList();

    // Attempts come oldest first, so a later one replaces an earlier one.
    final latestByQuestion = <int, Attempt>{};
    final currentByExam = <int, Map<int, Attempt>>{};
    for (final attempt in attempts) {
      latestByQuestion[attempt.questionId] = attempt;
      final examId = attempt.examId;
      if (examId == null) continue;
      final start = runStarts[examId];
      if (start != null && attempt.attemptedAt.compareTo(start) < 0) continue;
      currentByExam.putIfAbsent(examId, () => {})[attempt.questionId] = attempt;
    }

    final papers = <PaperProgress>[];
    final questionIdsBySubject = <int, Set<int>>{};
    final paperCounts = <int, int>{};
    for (final exam in streamExams) {
      questionIdsBySubject
          .putIfAbsent(exam.subjectId, () => {})
          .addAll(exam.questionIds);
      paperCounts[exam.subjectId] = (paperCounts[exam.subjectId] ?? 0) + 1;

      final inPaper = exam.questionIds.toSet();
      final answers = {
        for (final entry
            in (currentByExam[exam.id] ?? const <int, Attempt>{}).entries)
          if (inPaper.contains(entry.key)) entry.key: entry.value,
      };
      String? lastTouchedAt;
      for (final attempt in answers.values) {
        if (lastTouchedAt == null ||
            attempt.attemptedAt.compareTo(lastTouchedAt) > 0) {
          lastTouchedAt = attempt.attemptedAt;
        }
      }
      papers.add(
        PaperProgress(
          exam: exam,
          subject: subjectById[exam.subjectId]!,
          answers: answers,
          lastTouchedAt: lastTouchedAt,
        ),
      );
    }

    final stats = <int, SubjectStats>{};
    final mistakes = <Attempt>[];
    for (final subject in subjects) {
      final ids = questionIdsBySubject[subject.id] ?? const <int>{};
      final latest = [
        for (final id in ids)
          if (latestByQuestion[id] != null) latestByQuestion[id]!,
      ];
      mistakes.addAll(latest.where((a) => !a.isCorrect));
      stats[subject.id] = SubjectStats(
        paperCount: paperCounts[subject.id] ?? 0,
        questionCount: ids.length,
        answeredCount: latest.length,
        correctCount: latest.where((a) => a.isCorrect).length,
      );
    }
    mistakes.sort((a, b) => b.attemptedAt.compareTo(a.attemptedAt));

    return StudyOverview(
      subjects: subjects,
      papers: papers,
      stats: stats,
      mistakeQuestionIds: [for (final a in mistakes) a.questionId],
    );
  }

  final List<Subject> subjects;

  /// Every downloaded paper of the stream.
  final List<PaperProgress> papers;

  /// By subject id.
  final Map<int, SubjectStats> stats;

  /// Questions whose latest answer was wrong, most recent first.
  final List<int> mistakeQuestionIds;

  int get questionsAnswered =>
      stats.values.fold(0, (sum, s) => sum + s.answeredCount);
  int get questionsCorrect =>
      stats.values.fold(0, (sum, s) => sum + s.correctCount);
  int get papersStarted => papers.where((p) => p.isStarted).length;

  double? get accuracy =>
      questionsAnswered == 0 ? null : questionsCorrect / questionsAnswered;

  /// Started papers, the one worked on last first.
  List<PaperProgress> get recentPapers =>
      papers.where((p) => p.isStarted).toList()
        ..sort((a, b) => b.lastTouchedAt!.compareTo(a.lastTouchedAt!));

  /// The unfinished paper worked on last.
  PaperProgress? get paperToContinue =>
      recentPapers.where((p) => p.isInProgress).firstOrNull;
}

/// The pack a local paper came from, without its version, or null for an id
/// that has no version part.
String? packIdOf(String sourcePackId) {
  final cut = sourcePackId.lastIndexOf('#');
  return cut <= 0 ? null : sourcePackId.substring(0, cut);
}

/// Downloading an update keeps the old version beside the new one
/// (Decision 034). Only the one imported last is shown.
List<Exam> latestVersions(List<Exam> exams) {
  final latest = <String, Exam>{};
  for (final exam in exams) {
    final key =
        '${packIdOf(exam.sourcePackId) ?? exam.sourcePackId}/${exam.packLocalId}';
    final current = latest[key];
    if (current == null || exam.id > current.id) latest[key] = exam;
  }
  return latest.values.toList();
}
