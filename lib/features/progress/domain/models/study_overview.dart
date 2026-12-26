import 'package:clock/clock.dart';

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

/// Every answer given in one stretch of seven days.
class StudyWeek {
  const StudyWeek({
    required this.weeksAgo,
    required this.answered,
    required this.correct,
  });

  /// Fewer answers than this say little about how the week went.
  static const minAnswers = 10;

  /// 0 is the last seven days.
  final int weeksAgo;
  final int answered;
  final int correct;

  /// 0.0–1.0, or null with too few answers to tell.
  double? get accuracy => answered < minAnswers ? null : correct / answered;
}

/// Where the current run of a paper begins among its stored answers.
///
/// Normally the id of the last answer before it: ids only grow, whatever the
/// phone's clock does. Runs started by older versions of the app noted the
/// time instead, and are still compared by it.
class RunStart {
  const RunStart.after(int attemptId)
      : _attemptId = attemptId,
        _time = null;
  const RunStart.at(String time)
      : _attemptId = null,
        _time = time;

  factory RunStart.fromJson(Object value) =>
      value is int ? RunStart.after(value) : RunStart.at(value as String);

  final int? _attemptId;
  final String? _time;

  bool includes(Attempt attempt) => _attemptId == null
      ? attempt.attemptedAt.compareTo(_time!) >= 0
      : attempt.id > _attemptId;

  Object toJson() => _attemptId ?? _time!;
}

/// Everything Home, Subjects and Progress say about one stream, worked out
/// from the exam and attempt rows each time and never stored.
class StudyOverview {
  const StudyOverview({
    required this.subjects,
    required this.papers,
    required this.stats,
    required this.mistakeQuestionIds,
    this.mistakesBySubject = const {},
    this.latestAnswers = const {},
    this.weeks = const [],
  });

  /// How many weeks [weeks] looks back over.
  static const weekCount = 5;

  factory StudyOverview.compute({
    required List<Subject> subjects,
    required List<Exam> exams,
    required List<Attempt> attempts,
    Map<int, RunStart> runStarts = const {},
    VersionAliases aliases = VersionAliases.none,
  }) {
    final subjectById = {for (final s in subjects) s.id: s};
    final streamExams = latestVersions(exams)
        .where((e) => subjectById.containsKey(e.subjectId))
        .toList();

    // Attempts come oldest first, so a later one replaces an earlier one.
    final latestByQuestion = <int, Attempt>{};
    final currentByExam = <int, Map<int, Attempt>>{};
    for (final attempt in attempts) {
      // An answer to an older version of a paper counts for the same
      // question in the version now installed.
      final questionId = aliases.question(attempt.questionId);
      latestByQuestion[questionId] = attempt;
      final givenExamId = attempt.examId;
      if (givenExamId == null) continue;
      final examId = aliases.exam(givenExamId);
      final start = runStarts[examId] ?? runStarts[givenExamId];
      if (start != null && !start.includes(attempt)) continue;
      currentByExam.putIfAbsent(examId, () => {})[questionId] = attempt;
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
    final subjectOf = <int, int>{};
    for (final subject in subjects) {
      final ids = questionIdsBySubject[subject.id] ?? const <int>{};
      for (final id in ids) {
        subjectOf[id] = subject.id;
      }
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

    final mistakeIds = [
      for (final a in mistakes) aliases.question(a.questionId),
    ];
    final mistakesBySubject = <int, List<int>>{};
    for (final id in mistakeIds) {
      mistakesBySubject.putIfAbsent(subjectOf[id]!, () => []).add(id);
    }

    final now = clock.now();
    final answered = List.filled(weekCount, 0);
    final correct = List.filled(weekCount, 0);
    for (final attempt in attempts) {
      if (!subjectOf.containsKey(aliases.question(attempt.questionId))) {
        continue;
      }
      final at = DateTime.tryParse(attempt.attemptedAt);
      if (at == null) continue;
      final days = now.difference(at).inDays;
      // A phone whose clock was ahead leaves answers "from the future".
      final week = days < 0 ? 0 : days ~/ 7;
      if (week >= weekCount) continue;
      answered[week]++;
      if (attempt.isCorrect) correct[week]++;
    }

    return StudyOverview(
      subjects: subjects,
      papers: papers,
      stats: stats,
      mistakeQuestionIds: mistakeIds,
      mistakesBySubject: mistakesBySubject,
      latestAnswers: latestByQuestion,
      weeks: [
        for (var i = weekCount - 1; i >= 0; i--)
          StudyWeek(weeksAgo: i, answered: answered[i], correct: correct[i]),
      ],
    );
  }

  final List<Subject> subjects;

  /// Every downloaded paper of the stream.
  final List<PaperProgress> papers;

  /// By subject id.
  final Map<int, SubjectStats> stats;

  /// Questions whose latest answer was wrong, most recent first.
  final List<int> mistakeQuestionIds;

  /// The same, by subject id. A subject without mistakes is absent.
  final Map<int, List<int>> mistakesBySubject;

  /// The last answer to each question, by question id, wherever it was given.
  final Map<int, Attempt> latestAnswers;

  /// The last [weekCount] weeks, oldest first.
  final List<StudyWeek> weeks;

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

/// Where an older installed version of a paper points in the newest one.
///
/// Updating a paper keeps the old version beside the new one, with new
/// question rows (Decision 034). Answers, mistakes and saved questions keep
/// their old ids, so without this a paper would look unstarted after an
/// update. A question is the same across versions when its pack-local id
/// (such as `biology-2017-natural_science-q12`) is.
class VersionAliases {
  const VersionAliases._(this._questions, this._exams);

  static const none = VersionAliases._({}, {});

  /// [localIdOf] has the pack-local id of every question, by question id.
  factory VersionAliases.from(List<Exam> exams, Map<int, String> localIdOf) {
    final groups = <String, List<Exam>>{};
    for (final exam in exams) {
      final key =
          '${packIdOf(exam.sourcePackId) ?? exam.sourcePackId}/${exam.packLocalId}';
      groups.putIfAbsent(key, () => []).add(exam);
    }
    final questionAliases = <int, int>{};
    final examAliases = <int, int>{};
    for (final group in groups.values) {
      if (group.length < 2) continue;
      final latest = group.reduce((a, b) => a.id > b.id ? a : b);
      final latestByLocalId = {
        for (final id in latest.questionIds)
          if (localIdOf[id] != null) localIdOf[id]!: id,
      };
      for (final exam in group) {
        if (exam.id == latest.id) continue;
        examAliases[exam.id] = latest.id;
        for (final id in exam.questionIds) {
          final target = latestByLocalId[localIdOf[id]];
          // A question the update removed keeps its own id.
          if (target != null) questionAliases[id] = target;
        }
      }
    }
    return VersionAliases._(questionAliases, examAliases);
  }

  final Map<int, int> _questions;
  final Map<int, int> _exams;

  int question(int id) => _questions[id] ?? id;
  int exam(int id) => _exams[id] ?? id;
}
