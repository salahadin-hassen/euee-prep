import '../models/question.dart';

/// Question text, choices, explanation and figure of one question, keyed by
/// its id inside the pack.
typedef QuestionContentUpdate = ({
  String prompt,
  String choicesJson,
  String? explanation,
  String? imageReference,
});

abstract interface class QuestionRepository {
  Future<Question> insert(Question question);

  Future<List<Question>> getAll();

  /// The id inside its pack of every question, by question id. Unlike
  /// [getAll] it opens no protected content, so it stays quick however many
  /// papers are on the phone.
  Future<Map<int, String>> getPackLocalIds();

  Future<List<Question>> getByIds(List<int> ids);

  /// Whether this phone can open the pack's protected questions
  /// (Decision 046). Always true for unprotected packs.
  Future<bool> isPackReadable(String sourcePackId);

  /// Re-protects a pack's questions with this phone's key from a verified
  /// copy of the same version. Ids and answers are unchanged.
  Future<int> resealPack(
    String sourcePackId,
    Map<String, QuestionContentUpdate> byPackLocalId,
  );
}
