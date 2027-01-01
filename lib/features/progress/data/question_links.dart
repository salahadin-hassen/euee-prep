import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart' hide QuestionLink;
import '../../content/data/local_data_sources/question_local_data_source.dart';
import '../../content/domain/models/question.dart' as content;
import '../../content/domain/repositories/question_repository.dart';
import '../domain/models/study_overview.dart';

/// How the questions in [pairs] (old id to new id) changed. Each pair is
/// compared once, when an update is first seen, and remembered.
Future<Map<int, QuestionLink>> readQuestionLinks(
  AppDatabase db,
  QuestionRepository questions,
  Map<int, int> pairs,
) async {
  if (pairs.isEmpty) return const {};
  final links = {
    for (final row in await db.select(db.questionLinks).get())
      if (pairs[row.oldQuestionId] == row.newQuestionId)
        row.oldQuestionId: QuestionLink(
          newId: row.newQuestionId,
          choices: row.choicesJson == null
              ? null
              : (jsonDecode(row.choicesJson!) as List).cast<int?>(),
          correctIndex: row.correctChoiceIndex,
        ),
  };
  final missing = [
    for (final e in pairs.entries)
      if (!links.containsKey(e.key)) e,
  ];
  if (missing.isEmpty) return links;

  final byId = {
    for (final q in await questions.getByIds({
      for (final e in missing) ...[e.key, e.value]
    }.toList()))
      q.id: q,
  };
  final found = <int, QuestionLink>{};
  for (final MapEntry(key: oldId, value: newId) in missing) {
    final before = byId[oldId], after = byId[newId];
    if (before == null || after == null) continue;
    // Not readable on this phone now; perhaps after a new download.
    if (_isUnreadable(before) || _isUnreadable(after)) continue;
    found[oldId] = QuestionLink.between(
      oldPrompt: before.prompt,
      oldChoices: _choices(before),
      newId: newId,
      newPrompt: after.prompt,
      newChoices: _choices(after),
      correctIndex: after.correctChoiceIndex,
    );
  }
  try {
    await db.batch((batch) => batch.insertAllOnConflictUpdate(
          db.questionLinks,
          [
            for (final e in found.entries)
              QuestionLinksCompanion.insert(
                oldQuestionId: Value(e.key),
                newQuestionId: e.value.newId,
                choicesJson: Value(e.value.choices == null
                    ? null
                    : jsonEncode(e.value.choices)),
                correctChoiceIndex: e.value.correctIndex,
              ),
          ],
        ));
  } catch (_) {
    // A full phone: they are compared again next time.
  }
  return {...links, ...found};
}

bool _isUnreadable(content.Question q) =>
    q.prompt == QuestionLocalDataSource.unreadablePrompt;

List<String> _choices(content.Question q) =>
    (jsonDecode(q.choicesJson) as List).cast<String>();
