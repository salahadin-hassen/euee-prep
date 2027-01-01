import 'package:clock/clock.dart';

import '../../../content/domain/models/exam.dart';
import '../../../subjects/domain/models/subject.dart';
import 'attempt.dart';
import 'exam_result.dart';

/// Where one downloaded paper stands in its current run.
class PaperProgress {
  const PaperProgress({
    required this.exam,
    required this.subject,
    required this.answers,
    this.lastTouchedAt,
    this.lastExam,
  });

  final Exam exam;
  final Subject subject;

  /// Latest answer to each question, by question id.
  final Map<int, Attempt> answers;
  final String? lastTouchedAt;

  /// The timed exam handed in last. Practice never changes it.
  final ExamResult? lastExam;

  int get total => exam.questionIds.length;
  int get answered => answers.length;
  int get correct => isHandedIn
      ? lastExam!.correct
      : answers.values.where((a) => a.isCorrect).length;

  /// Nothing was practised since the timed exam: the paper is done, its blank
  /// questions included, and its score is the exam's.
  bool get isHandedIn =>
      lastExam != null &&
      lastExam!.total == total &&
      answers.values.every((a) => a.mode == 'simulation');

  bool get isStarted => answered > 0 || isHandedIn;
  bool get isFinished => total > 0 && (answered >= total || isHandedIn);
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

  /// Whether this run began after [other]. One noted by id is always newer
  /// than one noted by time, which only older versions of the app wrote.
  bool isAfter(RunStart other) {
    final id = _attemptId, otherId = other._attemptId;
    if (id != null && otherId != null) return id > otherId;
    if (id != null || otherId != null) return id != null;
    return _time!.compareTo(other._time!) > 0;
  }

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
    List<ExamResult> examResults = const [],
  }) {
    final subjectById = {for (final s in subjects) s.id: s};
    final streamExams = latestVersions(exams)
        .where((e) => subjectById.containsKey(e.subjectId))
        .toList();

    // A paper started again under any of its versions was started again.
    final startOf = <int, RunStart>{};
    for (final MapEntry(key: id, value: start) in runStarts.entries) {
      final examId = aliases.exam(id);
      final known = startOf[examId];
      if (known == null || start.isAfter(known)) startOf[examId] = start;
    }
    // Oldest first as well, so the last one stays.
    final lastExamOf = {
      for (final result in examResults) aliases.exam(result.examId): result,
    };

    // Attempts come oldest first, so a later one replaces an earlier one.
    final latestByQuestion = <int, Attempt>{};
    final currentByExam = <int, Map<int, Attempt>>{};
    for (final given in attempts) {
      // An answer to an older version of a paper counts for the same
      // question in the version now installed, marked by its key.
      final attempt = aliases.attempt(given);
      if (attempt == null) continue;
      final questionId = attempt.questionId;
      latestByQuestion[questionId] = attempt;
      final givenExamId = attempt.examId;
      if (givenExamId == null) continue;
      final examId = aliases.exam(givenExamId);
      final start = startOf[examId];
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
      final lastExam = lastExamOf[exam.id];
      papers.add(
        PaperProgress(
          exam: exam,
          subject: subjectById[exam.subjectId]!,
          answers: answers,
          // An exam handed in blank has no answers to date it by.
          lastTouchedAt: lastTouchedAt ?? lastExam?.handedInAt,
          lastExam: lastExam,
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
      for (final a in mistakes) a.questionId,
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

/// How a question changed between an older version of its paper and the newest.
class QuestionLink {
  const QuestionLink({
    required this.newId,
    required this.choices,
    required this.correctIndex,
  });

  /// Compares the texts as the student saw them; only spacing is ignored. A
  /// reworded question counts as another one: whether the old answer still
  /// fits can't be told, and a wrong mark is worse than an open question.
  factory QuestionLink.between({
    required String oldPrompt,
    required List<String> oldChoices,
    required int newId,
    required String newPrompt,
    required List<String> newChoices,
    required int correctIndex,
  }) {
    final from = oldChoices.map(_plain).toList();
    final to = newChoices.map(_plain).toList();
    int? place(int i) {
      if (i < to.length && to[i] == from[i]) return i;
      final at = to.indexOf(from[i]);
      return at < 0 ? null : at;
    }

    return QuestionLink(
      newId: newId,
      choices: _plain(oldPrompt) != _plain(newPrompt)
          ? null
          : [for (var i = 0; i < from.length; i++) place(i)],
      correctIndex: correctIndex,
    );
  }

  static String _plain(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ');

  final int newId;

  /// For each old option its place now, or null where it is gone. Null when
  /// the question was replaced.
  final List<int?>? choices;
  final int correctIndex;
}

/// Where an older installed version of a paper points in the newest one.
///
/// Updating a paper keeps the old version beside the new one, with new
/// question rows (Decision 034). Answers, mistakes and saved questions keep
/// their old ids, so without this a paper would look unstarted after an
/// update. A question is the same across versions when its pack-local id
/// (such as `biology-2017-natural_science-q12`) is.
class VersionAliases {
  const VersionAliases._(this._questions, this._exams, this._links);

  static const none = VersionAliases._({}, {}, {});

  /// [localIdOf] has the pack-local id of every question, by question id;
  /// [links] what is known about how a question changed, by its old id.
  factory VersionAliases.from(
    List<Exam> exams,
    Map<int, String> localIdOf, {
    Map<int, QuestionLink> links = const {},
  }) {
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
    return VersionAliases._(questionAliases, examAliases, links);
  }

  final Map<int, int> _questions;
  final Map<int, int> _exams;
  final Map<int, QuestionLink> _links;

  /// The question now in the place of each older one, by old id.
  Map<int, int> get questions => _questions;

  /// Where option [choice] of question [id] is in the newest version, or null
  /// when the question was replaced or the option is gone. Without a link (the
  /// old text can't be read on this phone) it is taken to be where it was.
  int? choice(int id, int choice) {
    final link = _linkOf(id);
    if (link == null) return choice;
    final places = link.choices;
    return places == null || choice >= places.length ? null : places[choice];
  }

  /// [attempt] as an answer to the newest version, marked by its key, or null
  /// when it does not answer that question any more. The stored row stays.
  Attempt? attempt(Attempt attempt) {
    final target = _questions[attempt.questionId];
    if (target == null) return attempt;
    final chosen = choice(attempt.questionId, attempt.selectedChoiceIndex);
    if (chosen == null) return null;
    final link = _linkOf(attempt.questionId);
    return Attempt(
      id: attempt.id,
      questionId: target,
      selectedChoiceIndex: chosen,
      isCorrect: link == null ? attempt.isCorrect : chosen == link.correctIndex,
      attemptedAt: attempt.attemptedAt,
      mode: attempt.mode,
      durationSeconds: attempt.durationSeconds,
      subjectId: attempt.subjectId,
      chapterId: attempt.chapterId,
      examId: attempt.examId,
    );
  }

  QuestionLink? _linkOf(int id) {
    final link = _links[id];
    return link != null && link.newId == _questions[id] ? link : null;
  }

  int question(int id) => _questions[id] ?? id;
  int exam(int id) => _exams[id] ?? id;
}
