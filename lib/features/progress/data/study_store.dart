import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart' hide Attempt, ExamResult;
import '../domain/models/attempt.dart';
import '../domain/models/exam_result.dart';
import '../domain/models/study_overview.dart';
import '../domain/repositories/attempt_repository.dart';

/// A timed exam that has not been handed in yet, written as it goes so that a
/// phone that closes the app doesn't cost the student the exam.
class ExamDraft {
  const ExamDraft({
    required this.examId,
    required this.startedAt,
    required this.deadline,
    required this.currentIndex,
    required this.answers,
    required this.flaggedQuestionIds,
  });

  factory ExamDraft.fromJson(Map<String, dynamic> json) => ExamDraft(
        examId: json['exam_id'] as int,
        startedAt: DateTime.parse(json['started_at'] as String),
        deadline: DateTime.parse(json['deadline'] as String),
        currentIndex: json['index'] as int,
        answers: {
          for (final e in (json['answers'] as Map).entries)
            int.parse(e.key as String): e.value as int,
        },
        flaggedQuestionIds: (json['flagged'] as List).cast<int>().toSet(),
      );

  final int examId;
  final DateTime startedAt;

  /// The clock keeps running while the app is closed, as in the exam hall.
  final DateTime deadline;
  final int currentIndex;

  /// Chosen option by question id.
  final Map<int, int> answers;
  final Set<int> flaggedQuestionIds;

  /// The same exam in the version of its paper now installed, so that an
  /// update does not leave the draft pointing at a paper no longer shown.
  ExamDraft inNewestVersion(VersionAliases aliases) => ExamDraft(
        examId: aliases.exam(examId),
        startedAt: startedAt,
        deadline: deadline,
        currentIndex: currentIndex,
        answers: {
          for (final MapEntry(key: id, value: chosen) in answers.entries)
            if (aliases.choice(id, chosen) case final now?)
              aliases.question(id): now,
        },
        flaggedQuestionIds: flaggedQuestionIds.map(aliases.question).toSet(),
      );

  Map<String, dynamic> toJson() => {
        'exam_id': examId,
        'started_at': startedAt.toUtc().toIso8601String(),
        'deadline': deadline.toUtc().toIso8601String(),
        'index': currentIndex,
        'answers': {for (final e in answers.entries) '${e.key}': e.value},
        'flagged': flaggedQuestionIds.toList(),
      };
}

/// Small study facts kept on the phone in the `settings` table: which
/// questions were saved, and when each paper was last started over.
///
/// Attempts are append-only (Decision 016), so starting a paper again can't
/// clear its old answers. Instead the last answer stored before it is noted
/// here, and only answers stored after that one count towards the paper.
class StudyStore {
  StudyStore(this._database);

  final AppDatabase _database;

  static const _savedKey = 'saved_question_ids';
  static const _runsKey = 'paper_started_at';
  static const _draftKey = 'exam_draft';

  Future<ExamDraft?> examDraft() async {
    final value = await _database.getSetting(_draftKey);
    if (value == null || value.isEmpty) return null;
    return ExamDraft.fromJson(jsonDecode(value) as Map<String, dynamic>);
  }

  /// Pass null once the exam is handed in or given up.
  Future<void> setExamDraft(ExamDraft? draft) => _database.setSetting(
        _draftKey,
        draft == null ? '' : jsonEncode(draft.toJson()),
      );

  /// Saved question ids, newest first.
  Future<List<int>> savedQuestionIds() async {
    final value = await _database.getSetting(_savedKey);
    if (value == null || value.isEmpty) return const [];
    return (jsonDecode(value) as List).cast<int>();
  }

  Future<void> setSaved(int questionId, {required bool saved}) =>
      _database.transaction(() async {
        final ids = [...await savedQuestionIds()]..remove(questionId);
        if (saved) ids.insert(0, questionId);
        await _database.setSetting(_savedKey, jsonEncode(ids));
      });

  /// Start of the current run of each paper, by exam id.
  Future<Map<int, RunStart>> runStarts() async {
    final value = await _database.getSetting(_runsKey);
    if (value == null || value.isEmpty) return const {};
    return {
      for (final entry in (jsonDecode(value) as Map).entries)
        int.parse(entry.key as String): RunStart.fromJson(entry.value as Object),
    };
  }

  /// Stores [answers] in one go: all of them or, when the phone is full for
  /// example, none, and the call throws. With [newRunOf] the paper starts over
  /// first; with [endsExam] the exam draft is cleared too, and [examResult]
  /// is what the student will always find as that exam's result.
  Future<void> recordAnswers(
    AttemptRepository attempts,
    List<Attempt> answers, {
    int? newRunOf,
    bool endsExam = false,
    ExamResult? examResult,
  }) =>
      _database.transaction(() async {
        if (newRunOf != null) await _startRun(newRunOf);
        for (final answer in answers) {
          await attempts.insert(answer);
        }
        if (examResult != null) await _insertResult(examResult);
        if (endsExam) await setExamDraft(null);
      });

  Future<void> _insertResult(ExamResult result) =>
      _database.into(_database.examResults).insert(
            ExamResultsCompanion.insert(
              examId: result.examId,
              handedInAt: result.handedInAt,
              answersJson: jsonEncode({
                for (final e in result.answers.entries) '${e.key}': e.value,
              }),
              correctCount: result.correct,
              totalCount: result.total,
              secondsUsed: result.secondsUsed,
            ),
          );

  /// Every timed exam handed in, oldest first.
  Future<List<ExamResult>> examResults() async {
    final rows = await (_database.select(_database.examResults)
          ..orderBy([(r) => OrderingTerm(expression: r.id)]))
        .get();
    return [
      for (final row in rows)
        ExamResult(
          examId: row.examId,
          handedInAt: row.handedInAt,
          answers: {
            for (final e in (jsonDecode(row.answersJson) as Map).entries)
              int.parse(e.key as String): e.value as int,
          },
          correct: row.correctCount,
          total: row.totalCount,
          secondsUsed: row.secondsUsed,
        ),
    ];
  }

  Future<void> _startRun(int examId) async {
    final lastId = _database.attempts.id.max();
    final row = await (_database.selectOnly(_database.attempts)
          ..addColumns([lastId]))
        .getSingle();
    final starts = {
      ...await runStarts(),
      examId: RunStart.after(row.read(lastId) ?? 0),
    };
    await _database.setSetting(
      _runsKey,
      jsonEncode({
        for (final e in starts.entries) '${e.key}': e.value.toJson(),
      }),
    );
  }
}
