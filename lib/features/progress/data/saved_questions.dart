import '../domain/models/study_overview.dart';
import 'study_store.dart';

/// Removes a saved question, also when it was saved under an older version of
/// its paper: the stored id then differs from [questionId].
Future<void> removeSavedQuestion(
  StudyStore store,
  VersionAliases aliases,
  int questionId,
) async {
  for (final id in await store.savedQuestionIds()) {
    if (aliases.question(id) == questionId) {
      await store.setSaved(id, saved: false);
    }
  }
}
