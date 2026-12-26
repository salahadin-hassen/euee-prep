import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/security/content_cipher.dart';
import '../../../../core/security/content_protection.dart';
import '../models/question_persistence_model.dart';

/// Question text, choices, explanation and figure of one question.
typedef QuestionContent = ({
  String prompt,
  String choicesJson,
  String? explanation,
  String? imageReference,
});

/// Every read and write of question content goes through here, so paid
/// content is sealed on the way in and opened on the way out in one place
/// (Decision 046). Without [protection] (tests, and phones with no
/// Keystore) content is stored as before.
class QuestionLocalDataSource {
  QuestionLocalDataSource(this._database, {ContentProtection? protection})
      : _protection = protection;

  final AppDatabase _database;
  final ContentProtection? _protection;

  /// Opened content by question id. Question rows are insert-only
  /// (Decision 034), so an entry never goes stale; re-sealing clears it.
  final Map<int, QuestionContent> _opened = {};

  /// Shown in place of content that cannot be opened on this phone.
  static const String unreadablePrompt =
      'This question can\'t be read on this phone. Download the paper again '
      'to restore it.';

  Future<QuestionPersistenceModel> insert(
    QuestionPersistenceModel question,
  ) async {
    final stored = await _sealIfProtected(
      question.sourcePackId,
      question.packLocalId,
      (
        prompt: question.prompt,
        choicesJson: question.choicesJson,
        explanation: question.explanation,
        imageReference: question.imageReference,
      ),
    );
    await _database.transaction(() async {
      await _database.into(_database.questions).insert(
            QuestionsCompanion.insert(
              id: Value(question.id),
              sourcePackId: question.sourcePackId,
              packLocalId: question.packLocalId,
              prompt: stored.prompt,
              choicesJson: stored.choicesJson,
              correctChoiceIndex: question.correctChoiceIndex,
              explanation: Value(stored.explanation),
              textbookReference: Value(question.textbookReference),
              examYearEc: Value(question.examYearEc),
              imageReference: Value(stored.imageReference),
              graphReference: Value(question.graphReference),
              diagramReference: Value(question.diagramReference),
              tableReference: Value(question.tableReference),
            ),
          );

      if (question.topicIds.isNotEmpty) {
        await _database.batch((batch) {
          batch.insertAll(
            _database.questionTopics,
            question.topicIds
                .map(
                  (topicId) => QuestionTopicsCompanion(
                    questionId: Value(question.id),
                    topicId: Value(topicId),
                  ),
                )
                .toList(),
          );
        });
      }
    });
    return question;
  }

  Future<List<QuestionPersistenceModel>> getAll() async {
    final rows = await _database.select(_database.questions).get();
    return _map(rows);
  }

  Future<Map<int, String>> getPackLocalIds() async {
    final questions = _database.questions;
    final rows = await (_database.selectOnly(questions)
          ..addColumns([questions.id, questions.packLocalId]))
        .get();
    return {
      for (final row in rows)
        row.read(questions.id)!: row.read(questions.packLocalId)!,
    };
  }

  Future<List<QuestionPersistenceModel>> getByIds(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await (_database.select(_database.questions)
          ..where((q) => q.id.isIn(ids)))
        .get();
    return _map(rows);
  }

  /// Whether the sealed questions of [sourcePackId] open with this phone's
  /// key. False after the database was restored onto another phone.
  Future<bool> isPackReadable(String sourcePackId) async {
    final protection = _protection;
    if (protection == null) return true;
    final row = await (_database.select(_database.questions)
          ..where((q) => q.sourcePackId.equals(sourcePackId))
          ..limit(1))
        .getSingleOrNull();
    if (row == null || !ContentCipher.isSealed(row.prompt)) return true;
    final cipher = await protection.cipher();
    if (cipher == null) return false;
    try {
      cipher.open(
          row.prompt, _context(row.sourcePackId, row.packLocalId, 'prompt'));
      return true;
    } on ContentSealException {
      return false;
    }
  }

  /// Re-seals a pack's questions with this phone's key, from a freshly
  /// downloaded and checksum-verified copy of the same pack version. Only the
  /// content fields change; ids, answers and attempts are untouched.
  Future<int> resealPack(
    String sourcePackId,
    Map<String, QuestionContent> byPackLocalId,
  ) async {
    var updated = 0;
    await _database.transaction(() async {
      final rows = await (_database.select(_database.questions)
            ..where((q) => q.sourcePackId.equals(sourcePackId)))
          .get();
      for (final row in rows) {
        final fresh = byPackLocalId[row.packLocalId];
        if (fresh == null) continue;
        final stored =
            await _sealIfProtected(sourcePackId, row.packLocalId, fresh);
        await (_database.update(_database.questions)
              ..where((q) => q.id.equals(row.id)))
            .write(QuestionsCompanion(
          prompt: Value(stored.prompt),
          choicesJson: Value(stored.choicesJson),
          explanation: Value(stored.explanation),
          imageReference: Value(stored.imageReference),
        ));
        _opened.remove(row.id);
        updated++;
      }
    });
    return updated;
  }

  /// Seals questions that older versions stored in plain text, in place and
  /// in batches; ids, answers and attempts are untouched. Safe to run again:
  /// sealed rows are skipped. Returns how many questions it sealed.
  Future<int> sealExisting({int batchSize = 200}) async {
    if (await _protection?.cipher() == null) return 0;
    var sealed = 0;
    while (true) {
      final rows = await (_database.select(_database.questions)
            ..where((q) => q.prompt.like('${ContentCipher.prefix}%').not())
            ..limit(batchSize))
          .get();
      if (rows.isEmpty) return sealed;
      var progressed = true;
      await _database.transaction(() async {
        for (final row in rows) {
          final stored = await _sealIfProtected(row.sourcePackId, row.packLocalId, (
            prompt: row.prompt,
            choicesJson: row.choicesJson,
            explanation: row.explanation,
            imageReference: row.imageReference,
          ));
          if (!ContentCipher.isSealed(stored.prompt)) {
            progressed = false;
            return;
          }
          await (_database.update(_database.questions)
                ..where((q) => q.id.equals(row.id)))
              .write(QuestionsCompanion(
            prompt: Value(stored.prompt),
            choicesJson: Value(stored.choicesJson),
            explanation: Value(stored.explanation),
            imageReference: Value(stored.imageReference),
          ));
        }
      });
      if (!progressed) return sealed;
      sealed += rows.length;
    }
  }

  Future<QuestionContent> _sealIfProtected(
    String sourcePackId,
    String packLocalId,
    QuestionContent content,
  ) async {
    final cipher = await _protection?.cipher();
    if (cipher == null) return content;
    String seal(String value, String field) =>
        cipher.seal(value, _context(sourcePackId, packLocalId, field));
    return (
      prompt: seal(content.prompt, 'prompt'),
      choicesJson: seal(content.choicesJson, 'choices'),
      explanation: content.explanation == null
          ? null
          : seal(content.explanation!, 'explanation'),
      imageReference: content.imageReference == null
          ? null
          : seal(content.imageReference!, 'image'),
    );
  }

  static String _context(
          String sourcePackId, String packLocalId, String field) =>
      'question|$sourcePackId|$packLocalId|$field';

  Future<List<QuestionPersistenceModel>> _map(List<Question> rows) async {
    final links = await _database.select(_database.questionTopics).get();
    final topicIdsByQuestion = <int, List<int>>{};
    for (final link in links) {
      topicIdsByQuestion
          .putIfAbsent(link.questionId, () => <int>[])
          .add(link.topicId);
    }
    final result = <QuestionPersistenceModel>[];
    for (final row in rows) {
      result.add(_mapRow(
        row,
        await _open(row),
        topicIdsByQuestion[row.id] ?? const <int>[],
      ));
    }
    return result;
  }

  Future<QuestionContent> _open(Question row) async {
    final stored = (
      prompt: row.prompt,
      choicesJson: row.choicesJson,
      explanation: row.explanation,
      imageReference: row.imageReference,
    );
    if (!ContentCipher.isSealed(row.prompt)) return stored;
    final cached = _opened[row.id];
    if (cached != null) return cached;

    final cipher = await _protection?.cipher();
    try {
      if (cipher == null) throw const ContentSealException('no key');
      String open(String value, String field) => cipher.open(
          value, _context(row.sourcePackId, row.packLocalId, field));
      final opened = (
        prompt: open(row.prompt, 'prompt'),
        choicesJson: open(row.choicesJson, 'choices'),
        explanation: row.explanation == null
            ? null
            : open(row.explanation!, 'explanation'),
        imageReference: row.imageReference == null
            ? null
            : open(row.imageReference!, 'image'),
      );
      return _opened[row.id] = opened;
    } on ContentSealException {
      // Restored from another phone, or changed on disk: never crash, and
      // never show scrambled text.
      final choices = List<String>.filled(
        row.correctChoiceIndex + 1 < 4 ? 4 : row.correctChoiceIndex + 1,
        '—',
      );
      return (
        prompt: unreadablePrompt,
        choicesJson: jsonEncode(choices),
        explanation: null,
        imageReference: null,
      );
    }
  }

  QuestionPersistenceModel _mapRow(
    Question row,
    QuestionContent content,
    List<int> topicIds,
  ) {
    return QuestionPersistenceModel(
      id: row.id,
      sourcePackId: row.sourcePackId,
      packLocalId: row.packLocalId,
      prompt: content.prompt,
      choicesJson: content.choicesJson,
      correctChoiceIndex: row.correctChoiceIndex,
      topicIds: List.unmodifiable(topicIds),
      explanation: content.explanation,
      textbookReference: row.textbookReference,
      examYearEc: row.examYearEc,
      imageReference: content.imageReference,
      graphReference: row.graphReference,
      diagramReference: row.diagramReference,
      tableReference: row.tableReference,
    );
  }
}
