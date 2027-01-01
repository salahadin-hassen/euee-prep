/// One timed exam as it was handed in. It never changes afterwards.
class ExamResult {
  const ExamResult({
    required this.examId,
    required this.handedInAt,
    required this.answers,
    required this.correct,
    required this.total,
    required this.secondsUsed,
  });

  /// The paper, in the version the exam was taken on.
  final int examId;
  final String handedInAt;

  /// Chosen option by question id. Blank questions are absent.
  final Map<int, int> answers;
  final int correct;
  final int total;
  final int secondsUsed;
}
