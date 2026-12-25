// Runs the app as a student who has studied for three weeks, to look at the
// screens with data in them:
//
//   flutter build apk --debug -t tool/demo_data.dart
//
// Everything lives in memory: the phone's own progress is neither read nor
// changed, and an ordinary build shows it again. Nothing in lib/ uses this
// file, so it can't end up in a release. The questions are made up.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide Column;
import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/progress/data/study_store.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/subjects/domain/services/subject_catalog.dart';
import 'package:euee_prep/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await demoDatabase();
  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        lifetimeAccessProvider.overrideWith((ref) => true),
        networkClientProvider.overrideWithValue(_DemoNetwork()),
      ],
      child: const EueePrepApp(),
    ),
  );
}

/// Offline, except that it serves the paid notes someone has put on this phone
/// as `files/demo-notes/<subject>.zip`. The notes themselves are never part of
/// the build.
class _DemoNetwork implements NetworkClient {
  Future<Directory> get _folder async => Directory(
        '${(await getApplicationSupportDirectory()).path}/demo-notes',
      );

  @override
  Future<String> getString(Uri uri) async {
    final folder = await _folder;
    if (uri.path != '/api/notes' || !await folder.exists()) {
      throw NetworkRequestException(uri, 'demo');
    }
    return jsonEncode({
      'notes': [
        await for (final file in folder.list())
          if (file is File && file.path.endsWith('.zip'))
            {
              'subject_slug': file.uri.pathSegments.last.split('.').first,
              'version': '1.0.0',
              'size_bytes': await file.length(),
            },
      ],
    });
  }

  @override
  Future<HttpResult> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? jsonBody,
  }) =>
      throw NetworkRequestException(uri, 'demo');

  @override
  Future<void> downloadToFile(
    Uri uri, {
    required File destination,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    Map<String, String> headers = const {},
  }) async {
    // /api/notes/<subject>/<version>/download
    if (!uri.path.startsWith('/api/notes/')) {
      throw NetworkRequestException(uri, 'demo');
    }
    await File('${(await _folder).path}/${uri.pathSegments[2]}.zip')
        .copy(destination.path);
  }
}

/// Subject, year, questions, answered, share right, days since last touched.
const _papers = [
  ('physics', 2016, 60, 31, 0.58, 0),
  ('biology', 2016, 100, 100, 0.84, 2),
  ('mathematics', 2016, 60, 60, 0.71, 8),
  ('chemistry', 2016, 80, 44, 0.64, 10),
  ('english', 2016, 120, 120, 0.62, 16),
  ('sat', 2016, 60, 18, 0.56, 23),
  ('biology', 2015, 97, 0, 0.0, 0),
];

Future<AppDatabase> demoDatabase() async {
  // ignore: invalid_use_of_visible_for_testing_member
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final container =
      ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  final streams = container.read(streamRepositoryProvider);
  await streams.insert(const StreamModel(id: 1, slug: 'natural_science'));
  await streams.insert(const StreamModel(id: 2, slug: 'social_science'));
  await SubjectCatalog.ensureSeeded(
    streams,
    container.read(subjectRepositoryProvider),
  );
  final subjects =
      await container.read(subjectRepositoryProvider).getByStreamId(1);
  final idOf = {for (final s in subjects) s.slug: s.id};

  final random = Random(7);
  final now = DateTime.now().toUtc();
  final attempts = <AttemptsCompanion>[];
  final saved = <int>[];
  var questionId = 0;

  for (final (index, paper) in _papers.indexed) {
    final (slug, year, total, answered, share, daysAgo) = paper;
    final examId = index + 1;
    // The real pack ids, so questions land in their textbook units.
    final packId = '$slug-$year-natural_science#1';
    await db.into(db.contentPacks).insert(
          ContentPacksCompanion.insert(
            id: packId,
            packKey: '$slug-$year-natural_science',
            subjectId: idOf[slug]!,
            packVersion: '1',
            schemaVersion: '1',
            generatedAt: now.toIso8601String(),
            checksum: 'demo-$examId',
            minimumAppVersion: '1.0.0',
            importedAt: now.toIso8601String(),
          ),
        );
    await db.into(db.exams).insert(
          ExamsCompanion.insert(
            id: Value(examId),
            sourcePackId: packId,
            packLocalId: '$slug-$year',
            subjectId: idOf[slug]!,
            examYearEc: year,
          ),
        );
    // Exactly the share asked for, spread over the paper as mistakes are.
    final right = [
      for (var i = 0; i < answered; i++) i < (answered * share).round(),
    ]..shuffle(random);
    final finishedAt = now.subtract(Duration(days: daysAgo, minutes: 40));

    await db.batch((batch) {
      for (var i = 0; i < total; i++) {
        questionId++;
        final correct = random.nextInt(4);
        batch
          ..insert(
            db.questions,
            QuestionsCompanion.insert(
              id: Value(questionId),
              sourcePackId: packId,
              packLocalId: '$slug-$year-q${i + 1}',
              prompt: 'Sample question ${i + 1}. The real question from the '
                  'paper appears here.',
              choicesJson: jsonEncode([
                'First answer',
                'Second answer',
                'Third answer',
                'Fourth answer'
              ]),
              correctChoiceIndex: correct,
              explanation: const Value('The explanation appears here.'),
              examYearEc: Value(year),
            ),
          )
          ..insert(
            db.examQuestions,
            ExamQuestionsCompanion.insert(
              examId: examId,
              questionId: questionId,
              orderIndex: i,
            ),
          );
        if (i < answered) {
          attempts.add(
            AttemptsCompanion.insert(
              questionId: questionId,
              selectedChoiceIndex: right[i] ? correct : (correct + 1) % 4,
              isCorrect: right[i] ? 1 : 0,
              attemptedAt: finishedAt
                  .subtract(Duration(seconds: 50 * (answered - i)))
                  .toIso8601String(),
              subjectId: Value(idOf[slug]!),
              examId: Value(examId),
            ),
          );
          if (i % 29 == 11) saved.add(questionId);
        }
      }
    });
  }
  attempts.sort((a, b) => a.attemptedAt.value.compareTo(b.attemptedAt.value));
  await db.batch((batch) => batch.insertAll(db.attempts, attempts));
  final store = StudyStore(db);
  for (final id in saved) {
    await store.setSaved(id, saved: true);
  }
  await db.setSetting('preferred_stream_id', '1');
  container.dispose();
  return db;
}
