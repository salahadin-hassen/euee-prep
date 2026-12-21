// Local UI models — presentation layer only.
//
// Not domain models. QuestionUiModel is built from the real Question
// entity by question_mapper.dart. QuestionAttemptState is
// transient presentation state for one on-screen session — it is NOT
// the Attempt record itself.

import 'dart:typed_data';

/// Three interaction experiences over one underlying practice engine.
/// See the Practice/Exam UX spec (v3) for full reasoning per mode.
enum PracticeMode { learn, practice, exam }

class QuestionUiModel {
  const QuestionUiModel({
    required this.dbQuestionId,
    required this.questionId,
    required this.topicIds,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.textbookReference,
    this.image,
    this.examId,
    this.subjectId,
    this.source,
  });

  /// SQLite primary key — used for attempt persistence.
  final int dbQuestionId;

  /// Stable content-pack identity (e.g. "biology-2018-natural-science-q1").
  final String questionId;

  /// Decision 011: a question may tag multiple topics. Wrong answers
  /// must be attributed to every tagged topic in Focus Areas / weakest
  /// topic calculations.
  final List<String> topicIds;

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  /// Optional per PRD's Textbook-Based References requirement — degrades
  /// gracefully (line simply doesn't render) when absent.
  final String? textbookReference;

  /// Decoded question figure, or null when the question has none.
  final Uint8List? image;

  /// The paper and subject this question counts towards.
  final int? examId;
  final int? subjectId;

  /// e.g. "Biology 2017, question 12".
  final String? source;
}

/// Transient, session-scoped state for one question during a single
/// PracticeScreen session. Not persisted beyond the session except via
/// the Attempt repository write on submit.
class QuestionAttemptState {
  QuestionAttemptState({
    this.selectedIndex,
    this.isSubmitted = false,
    this.isFlagged = false,
  });

  int? selectedIndex;

  /// Learn/Practice: true once "Submit Answer" is tapped (feedback
  /// becomes visible). Exam: true as soon as an option is selected —
  /// exam questions have no separate submit step, selecting IS
  /// answering (Decision: matches real exam-taking behavior where you
  /// can change your answer freely until you submit the whole exam).
  bool isSubmitted;

  /// Exam Mode only. Session-scoped — cleared automatically on submit,
  /// never persisted as domain data.
  bool isFlagged;

  bool get isAnswered => selectedIndex != null;
}

/// Official EUEE pacing configuration — never user-entered, computed
/// proportionally from question count. See UX spec §5.
class ExamPacingConfig {
  const ExamPacingConfig._();

  static const int officialExamDurationMinutes = 210;
  static const int officialQuestionCount = 180;

  static double get officialSecondsPerQuestion =>
      (officialExamDurationMinutes * 60) / officialQuestionCount;

  static int sessionTimeSeconds(int questionCount) =>
      (questionCount * officialSecondsPerQuestion).round();
}
