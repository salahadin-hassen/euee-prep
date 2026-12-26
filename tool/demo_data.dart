// Runs the app as a student who has studied for three weeks, to look at the
// screens with data in them. It starts unpaid: to see it paid, tap a locked
// paper and then "I already paid: check my access". Opening it again locks it.
//
//
//   flutter build apk --profile -t tool/demo_data.dart
//
// Everything lives in memory: the phone's own progress is neither read nor
// changed, and an ordinary build shows it again. Nothing in lib/ uses this
// file, so it can't end up in a release. The questions are made up.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/navigation/app_intro.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/domain/account_repository.dart';
import 'package:euee_prep/features/exams/data/paper_list_provider.dart';
import 'package:euee_prep/features/progress/data/study_store.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/subjects/domain/services/subject_catalog.dart';
import 'package:euee_prep/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // How the start went on this phone, for `adb logcat -s flutter`.
  final clock = Stopwatch()..start();
  WidgetsBinding.instance.addTimingsCallback((frames) {
    if (clock.elapsed > const Duration(seconds: 8)) return;
    for (final f in frames) {
      final ms = f.totalSpan.inMilliseconds;
      // ignore: avoid_print
      if (ms > 34) print('slow frame $ms ms at ${clock.elapsedMilliseconds}');
    }
    // ignore: avoid_print
    print('${frames.length} frames by ${clock.elapsedMilliseconds}');
  });
  final (database, intro) = await (_openDemo(), IntroArt.load()).wait;
  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        // Every start is the first one: the long intro always plays.
        isFirstOpenProvider.overrideWith((ref) => true),
        networkClientProvider.overrideWithValue(_DemoNetwork()),
      ],
      child: EueePrepApp(intro: intro),
    ),
  );
}

/// The made-up student, prepared once a day: later starts open a copy of the
/// file at once, instead of reading seven papers first.
Future<AppDatabase> _openDemo() async {
  final folder = await getApplicationSupportDirectory();
  final day = DateTime.now().toIso8601String().substring(0, 10);
  final ready = File('${folder.path}/demo-$_seedVersion-$day.sqlite');
  if (!await ready.exists()) {
    await for (final file in folder.list()) {
      if (file is File && file.uri.pathSegments.last.startsWith('demo-')) {
        await file.delete();
      }
    }
    final seed = await demoDatabase(packs: await _packsOnPhone());
    await _signIn(seed);
    final part = File('${ready.path}.part');
    await seed.customStatement('VACUUM INTO ?', [part.path]);
    await seed.close();
    await part.rename(ready.path);
  }
  // Used for one run only, so every start is the same.
  final run = await ready.copy('${folder.path}/demo-run.sqlite');
  for (final end in ['-wal', '-shm', '-journal']) {
    final old = File('${run.path}$end');
    if (await old.exists()) await old.delete();
  }
  // ignore: invalid_use_of_visible_for_testing_member
  return AppDatabase.forTesting(NativeDatabase.createInBackground(run));
}

/// Raise it when the sample student changes.
const _seedVersion = 1;

Future<Directory> _papersFolder() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/demo-papers');

/// The real papers of [_papers] that are on this phone, by pack id.
Future<Map<String, String>> _packsOnPhone() async {
  final folder = await _papersFolder();
  final packs = <String, String>{};
  for (final (slug, year, _, _, _, _) in _papers) {
    final id = '$slug-$year-natural_science';
    final file = File('${folder.path}/$id.zip');
    if (!await file.exists()) continue;
    final entry = ZipDecoder()
        .decodeBytes(await file.readAsBytes())
        .findFile('content-pack.json')!;
    packs[id] = utf8.decode(entry.content as List<int>);
  }
  return packs;
}

/// A made-up student, signed in and not paid.
Future<void> _signIn(AppDatabase db) => db.into(db.accountSessions).insert(
      AccountSessionsCompanion.insert(
        userId: 'demo',
        email: const Value('student@example.com'),
        refreshToken: 'demo',
        signedInAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );

/// Offline, except that it serves the papers and paid notes someone has put on
/// this phone as `files/demo-papers/<pack id>.zip` and
/// `files/demo-notes/<subject>.zip`. They are never part of the build.
class _DemoNetwork implements NetworkClient {
  /// The app also checks the access by itself when it starts. The answer is
  /// "paid" only once the unlock screen, which asks for the price, was open.
  bool _hasSeenOffer = false;

  Future<Directory> get _folder async => Directory(
        '${(await getApplicationSupportDirectory()).path}/demo-notes',
      );

  @override
  Future<String> getString(Uri uri) async {
    if (uri.path == '/api/published-papers') return _paperList(uri);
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

  Future<String> _paperList(Uri uri) async {
    final folder = await _papersFolder();
    if (!await folder.exists()) throw NetworkRequestException(uri, 'demo');
    final papers = parsePaperList(
        await rootBundle.loadString('assets/papers/papers.json'));
    return jsonEncode({
      'papers': [
        for (final paper in papers)
          if (paper.stream == uri.queryParameters['stream'] &&
              File('${folder.path}/${paper.packId}.zip').existsSync())
            {
              ...paper.toJson(),
              'storage_path': 'demo',
              'published_at': 'demo',
              'updated_at': 'demo',
              'download_url':
                  '${uri.origin}/api/papers/${paper.packId}/1.0.0/download',
            },
      ],
    });
  }

  HttpResult _offer() {
    _hasSeenOffer = true;
    return HttpResult(200, jsonEncode({'available': false}));
  }

  @override
  Future<HttpResult> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? jsonBody,
  }) async =>
      switch (uri.path) {
        '/api/account/refresh' => HttpResult(
            200,
            jsonEncode({
              'access_token': 'demo',
              'refresh_token': 'demo',
              'expires_in': 3600,
              'user': {'id': 'demo', 'email': 'student@example.com'},
            }),
          ),
        '/api/me/entitlements' => HttpResult(
            200,
            jsonEncode({
              'entitlements': [
                if (_hasSeenOffer)
                  {
                    'product_id': lifetimeProductId,
                    'status': 'active',
                    'granted_at': DateTime.now().toUtc().toIso8601String(),
                  },
              ],
            }),
          ),
        '/api/purchases/product' => _offer(),
        _ => throw NetworkRequestException(uri, 'demo'),
      };

  @override
  Future<void> downloadToFile(
    Uri uri, {
    required File destination,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    Map<String, String> headers = const {},
  }) async {
    // /api/papers/<pack id>/<version>/download
    if (uri.path.startsWith('/api/papers/')) {
      await File('${(await _papersFolder()).path}/${uri.pathSegments[2]}.zip')
          .copy(destination.path);
      return;
    }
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

/// Uses the real paper wherever [packs] has it, by pack id.
Future<AppDatabase> demoDatabase({
  Map<String, String> packs = const {},
}) async {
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
  for (final (index, paper) in _papers.indexed) {
    final (slug, year, total, answered, share, daysAgo) = paper;
    final id = '$slug-$year-natural_science';
    final (examId, questions) = packs[id] == null
        ? await _insertSample(db, index, id, idOf[slug]!, year, total, random)
        : await _importReal(container, id, packs[id]!);
    final done = min(answered, questions.length);
    // Exactly the share asked for, spread over the paper as mistakes are.
    final right = [
      for (var i = 0; i < done; i++) i < (done * share).round(),
    ]..shuffle(random);
    final finishedAt = now.subtract(Duration(days: daysAgo, minutes: 40));
    for (final (i, (questionId, correct)) in questions.take(done).indexed) {
      attempts.add(
        AttemptsCompanion.insert(
          questionId: questionId,
          selectedChoiceIndex: right[i] ? correct : (correct + 1) % 4,
          isCorrect: right[i] ? 1 : 0,
          attemptedAt: finishedAt
              .subtract(Duration(seconds: 50 * (done - i)))
              .toIso8601String(),
          subjectId: Value(idOf[slug]!),
          examId: Value(examId),
        ),
      );
      if (i % 29 == 11) saved.add(questionId);
    }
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

/// An exam's id, and the id and right choice of each of its questions.
typedef _Seeded = (int, List<(int, int)>);

Future<_Seeded> _importReal(
  ProviderContainer container,
  String packId,
  String pack,
) async {
  final listed =
      parsePaperList(await rootBundle.loadString('assets/papers/papers.json'))
          .firstWhere((paper) => paper.packId == packId);
  await recordPackAccess(
    container.read(databaseProvider),
    packId,
    listed.access,
  );
  final result =
      await container.read(contentImportServiceProvider).import(pack);
  if (!result.isSuccess) throw StateError('$packId: ${result.issues}');
  final exam = (await container.read(examRepositoryProvider).getAll())
      .firstWhere((exam) => exam.sourcePackId == result.pack!.id);
  final questions = await container
      .read(questionRepositoryProvider)
      .getByIds(exam.questionIds);
  final correct = {for (final q in questions) q.id: q.correctChoiceIndex};
  return (exam.id, [for (final id in exam.questionIds) (id, correct[id]!)]);
}

/// Made-up questions. Their ids stay clear of the real papers'.
Future<_Seeded> _insertSample(
  AppDatabase db,
  int index,
  String id,
  int subjectId,
  int year,
  int total,
  Random random,
) async {
  final examId = 100000 + index;
  final now = DateTime.now().toUtc().toIso8601String();
  // The real pack ids, so questions land in their textbook units.
  final packId = '$id#1';
  await db.into(db.contentPacks).insert(
        ContentPacksCompanion.insert(
          id: packId,
          packKey: id,
          subjectId: subjectId,
          packVersion: '1',
          schemaVersion: '1',
          generatedAt: now,
          checksum: 'demo-$examId',
          minimumAppVersion: '1.0.0',
          importedAt: now,
        ),
      );
  await db.into(db.exams).insert(
        ExamsCompanion.insert(
          id: Value(examId),
          sourcePackId: packId,
          packLocalId: id,
          subjectId: subjectId,
          examYearEc: year,
        ),
      );
  final questions = [
    for (var i = 0; i < total; i++) (examId * 1000 + i, random.nextInt(4)),
  ];
  await db.batch((batch) {
    for (final (i, (questionId, correct)) in questions.indexed) {
      batch
        ..insert(
          db.questions,
          QuestionsCompanion.insert(
            id: Value(questionId),
            sourcePackId: packId,
            packLocalId: '$id-q${i + 1}',
            prompt: 'Sample question ${i + 1}. The real question from the '
                'paper appears here.',
            choicesJson: jsonEncode([
              'First answer',
              'Second answer',
              'Third answer',
              'Fourth answer',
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
    }
  });
  return (examId, questions);
}
