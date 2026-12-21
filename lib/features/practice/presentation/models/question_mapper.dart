import 'dart:convert';

import '../../../content/domain/models/exam.dart';
import '../../../content/domain/models/question.dart';
import 'practice_models.dart';

/// Decodes the `choices_json` column into the option list shown in practice.
///
/// The importer writes this column with `jsonEncode`, so it must be read back
/// with the matching JSON parser: choices routinely contain commas, quotes and
/// brackets (e.g. `"Option A, with a comma"`).
///
/// Throws [FormatException] when the stored value is not a JSON array of
/// strings — malformed content must fail loudly rather than render as
/// silently corrupted options.
List<String> decodeChoicesJson(String choicesJson) {
  final Object? decoded;
  try {
    decoded = jsonDecode(choicesJson);
  } on FormatException catch (e) {
    throw FormatException('choices_json is not valid JSON: ${e.message}');
  }
  if (decoded is! List) {
    throw const FormatException('choices_json must be a JSON array of strings');
  }
  return decoded.map((element) {
    if (element is! String) {
      throw const FormatException(
        'choices_json must be a JSON array of strings',
      );
    }
    return element;
  }).toList();
}

/// Maps a stored question to what the practice screens render.
///
/// [exam] and [subjectName] say which paper it belongs to, so that answers
/// given in a mixed set still count towards the right paper.
QuestionUiModel questionUiModelFrom(
  Question q, {
  Exam? exam,
  String? subjectName,
}) {
  final position = exam?.questionIds.indexOf(q.id) ?? -1;
  return QuestionUiModel(
    dbQuestionId: q.id,
    questionId: q.packLocalId,
    topicIds: const [],
    prompt: q.prompt,
    options: decodeChoicesJson(q.choicesJson),
    correctIndex: q.correctChoiceIndex,
    explanation: q.explanation ?? '',
    textbookReference: q.textbookReference,
    image: q.imageReference == null
        ? null
        : UriData.parse(q.imageReference!).contentAsBytes(),
    examId: exam?.id,
    subjectId: exam?.subjectId,
    source: exam == null || subjectName == null
        ? null
        : '$subjectName ${exam.examYearEc}, question ${position + 1}',
  );
}
