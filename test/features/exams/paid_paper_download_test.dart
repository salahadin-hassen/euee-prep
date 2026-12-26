import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/core/security/content_cipher.dart';
import 'package:euee_prep/core/security/content_protection.dart';
import 'package:euee_prep/features/content/data/local_data_sources/content_pack_local_data_source.dart';
import 'package:euee_prep/features/content/data/local_data_sources/drift_import_transaction.dart';
import 'package:euee_prep/features/content/data/local_data_sources/exam_local_data_source.dart';
import 'package:euee_prep/features/content/data/local_data_sources/question_local_data_source.dart';
import 'package:euee_prep/features/content/data/repositories/content_pack_repository_impl.dart';
import 'package:euee_prep/features/content/data/repositories/exam_repository_impl.dart';
import 'package:euee_prep/features/content/data/repositories/question_repository_impl.dart';
import 'package:euee_prep/features/content/domain/services/content_import_service.dart';
import 'package:euee_prep/features/exams/data/remote_data_sources/published_paper_remote_data_source.dart';
import 'package:euee_prep/features/exams/data/repositories/published_paper_repository_impl.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:euee_prep/features/exams/domain/services/paper_download_service.dart';
import 'package:euee_prep/features/streams/data/local_data_sources/stream_local_data_source.dart';
import 'package:euee_prep/features/streams/data/repositories/stream_repository_impl.dart';
import 'package:euee_prep/features/subjects/data/local_data_sources/subject_local_data_source.dart';
import 'package:euee_prep/features/subjects/data/repositories/subject_repository_impl.dart';

import 'support/fakes.dart';

/// Paid papers (Decision 046): the bearer token goes only where it should,
/// the server's refusals become actionable failures, and paid content is
/// every paper is sealed on the phone, and repaired by downloading it again.
void main() {
  const controlled = 'https://studio.test/api/papers/p/1.0.0/download';

  late db.AppDatabase database;
  late FakeNetworkClient network;
  late FakeKeyWrapper wrapper;
  late Directory tempRoot;
  late String? token;

  QuestionLocalDataSource questions() => QuestionLocalDataSource(
        database,
        protection: ContentProtection(database, wrapper),
      );

  ({PaperDownloadService service, QuestionLocalDataSource questions})
      build() {
    final packs = ContentPackRepositoryImpl(ContentPackLocalDataSource(database));
    final source = questions();
    final import = ContentImportService(
      contentPackRepository: packs,
      streamRepository: StreamRepositoryImpl(StreamLocalDataSource(database)),
      subjectRepository: SubjectRepositoryImpl(SubjectLocalDataSource(database)),
      questionRepository: QuestionRepositoryImpl(source),
      examRepository: ExamRepositoryImpl(ExamLocalDataSource(database)),
      transaction: DriftImportTransaction(database),
      currentAppVersion: '1.0.0',
    );
    return (
      service: PaperDownloadService(
        repository: PublishedPaperRepositoryImpl(
          remote: PublishedPaperRemoteDataSource(
              network: network, baseUrl: 'https://studio.test'),
          contentPackRepository: packs,
        ),
        contentPackRepository: packs,
        importService: import,
        network: network,
        temporaryDirectory: () async => tempRoot,
        installId: () async => 'install-1',
        accessToken: () async => token,
        recordAccess: (packId, access) =>
            recordPackAccess(database, packId, access),
      ),
      questions: source,
    );
  }

  PublishedPaper paper(PaperAccess access, {String url = controlled}) =>
      paperFromPackJson(fixtureJson(), downloadUrl: url, access: access);

  setUp(() async {
    database = db.AppDatabase.forTesting(NativeDatabase.memory());
    network = FakeNetworkClient()..downloadBytes = packZip(fixtureJson());
    wrapper = FakeKeyWrapper();
    tempRoot = await Directory.systemTemp.createTemp('paid_paper_tests');
    token = 'access-token-abc';
  });

  tearDown(() async {
    await database.close();
    try {
      await tempRoot.delete(recursive: true);
    } catch (_) {}
  });

  group('who gets the token', () {
    test('a paid paper sends the bearer token to the controlled endpoint',
        () async {
      final result = await build().service.download(paper(PaperAccess.paid));
      expect(result.isSuccess, isTrue);
      expect(network.downloadHeaders.single, {
        'X-Install-Id': 'install-1',
        'Authorization': 'Bearer access-token-abc',
      });
    });

    test('a free paper never sends the token', () async {
      final result = await build().service.download(paper(PaperAccess.trial));
      expect(result.isSuccess, isTrue);
      expect(network.downloadHeaders.single.containsKey('Authorization'),
          isFalse);
    });

    test('the token never goes to a Storage link', () async {
      await build().service.download(paper(PaperAccess.paid,
          url: 'https://storage.test/object/sign/p.zip?token=t'));
      expect(network.downloadHeaders.single, isEmpty);
    });

    test('signed out: a paid paper is asked for without a token', () async {
      token = null;
      await build().service.download(paper(PaperAccess.paid));
      expect(network.downloadHeaders.single.containsKey('Authorization'),
          isFalse);
    });
  });

  group("the server's refusals", () {
    test('401 asks the student to sign in', () async {
      network.downloadError = HttpStatusException(Uri.parse(controlled), 401);
      final result = await build().service.download(paper(PaperAccess.paid));
      expect(result.failure, PaperDownloadFailure.signInRequired);
    });

    test('403 on a paid paper means no unlock, and nothing is installed',
        () async {
      network.downloadError = HttpStatusException(Uri.parse(controlled), 403);
      final built = build();
      final result = await built.service.download(paper(PaperAccess.paid));
      expect(result.failure, PaperDownloadFailure.notEntitled);
      expect(await built.questions.getAll(), isEmpty);
    });
  });

  group('content on the phone', () {
    test('a paid paper is stored sealed and reads back as the original',
        () async {
      final plain = jsonDecode(fixtureJson()) as Map<String, dynamic>;
      final firstPrompt =
          ((plain['questions'] as List).first as Map)['prompt'] as String;

      final built = build();
      expect((await built.service.download(paper(PaperAccess.paid))).isSuccess,
          isTrue);

      final raw = await database.select(database.questions).get();
      expect(raw, isNotEmpty);
      expect(raw.every((q) => ContentCipher.isSealed(q.prompt)), isTrue);
      expect(raw.every((q) => ContentCipher.isSealed(q.choicesJson)), isTrue);
      expect(raw.any((q) => q.prompt.contains(firstPrompt)), isFalse);

      final read = await questions().getAll();
      expect(read.map((q) => q.prompt), contains(firstPrompt));
      expect(read.map((q) => q.correctChoiceIndex),
          raw.map((q) => q.correctChoiceIndex),
          reason: 'answers and ids are untouched');
    });

    test('a free paper is sealed too, and reads back as the original',
        () async {
      await build().service.download(paper(PaperAccess.trial));
      final raw = await database.select(database.questions).get();
      expect(raw.every((q) => ContentCipher.isSealed(q.prompt)), isTrue);
      expect(raw.every((q) => ContentCipher.isSealed(q.choicesJson)), isTrue);
      final read = await questions().getAll();
      expect(read.any((q) => q.prompt == QuestionLocalDataSource.unreadablePrompt),
          isFalse);
    });

    test('papers stored in plain text by an older version are sealed once',
        () async {
      // As an older app stored it: no protection.
      final legacy = build();
      await PaperDownloadService(
        repository: PublishedPaperRepositoryImpl(
          remote: PublishedPaperRemoteDataSource(
              network: network, baseUrl: 'https://studio.test'),
          contentPackRepository:
              ContentPackRepositoryImpl(ContentPackLocalDataSource(database)),
        ),
        contentPackRepository:
            ContentPackRepositoryImpl(ContentPackLocalDataSource(database)),
        importService: ContentImportService(
          contentPackRepository:
              ContentPackRepositoryImpl(ContentPackLocalDataSource(database)),
          streamRepository: StreamRepositoryImpl(StreamLocalDataSource(database)),
          subjectRepository:
              SubjectRepositoryImpl(SubjectLocalDataSource(database)),
          questionRepository:
              QuestionRepositoryImpl(QuestionLocalDataSource(database)),
          examRepository: ExamRepositoryImpl(ExamLocalDataSource(database)),
          transaction: DriftImportTransaction(database),
          currentAppVersion: '1.0.0',
        ),
        network: network,
        temporaryDirectory: () async => tempRoot,
      ).download(paper(PaperAccess.open));
      final plain = await QuestionLocalDataSource(database).getAll();
      expect((await database.select(database.questions).get())
              .any((q) => ContentCipher.isSealed(q.prompt)),
          isFalse);

      final sealedCount = await legacy.questions.sealExisting(batchSize: 2);
      expect(sealedCount, plain.length);
      final raw = await database.select(database.questions).get();
      expect(raw.every((q) => ContentCipher.isSealed(q.prompt)), isTrue);
      final read = await questions().getAll();
      expect(read.map((q) => q.prompt), plain.map((q) => q.prompt));
      expect(read.map((q) => q.id), plain.map((q) => q.id));
      expect(await legacy.questions.sealExisting(), 0, reason: 'runs once');
    });

    test('opening Home reads no protected content, however many papers',
        () async {
      await build().service.download(paper(PaperAccess.paid));
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(database),
          contentProtectionProvider
              .overrideWithValue(_NoOpening(database, wrapper)),
        ],
      );
      addTearDown(container.dispose);
      final repository = container.read(questionRepositoryProvider);
      final stream = (await database.select(database.streams).get()).single.id;

      final overview =
          await container.read(studyOverviewProvider(stream).future);
      expect(overview.papers, hasLength(1));
      expect(await repository.getPackLocalIds(), isNotEmpty);
      await expectLater(repository.getAll(), throwsStateError);
    });

    test('without a Keystore, papers are stored as before and still open',
        () async {
      wrapper.available = false;
      await build().service.download(paper(PaperAccess.trial));
      final raw = await database.select(database.questions).get();
      expect(raw.any((q) => ContentCipher.isSealed(q.prompt)), isFalse);
      expect(await questions().sealExisting(), 0);
    });

    test('with tiers off on the server, papers are sealed and open', () async {
      await build().service.download(paper(PaperAccess.open));
      final rows = await database.select(database.packAccessTiers).get();
      expect(rows.single.tier, 'open');
      final read = await questions().getAll();
      expect(read.any((q) => q.prompt == QuestionLocalDataSource.unreadablePrompt),
          isFalse);
    });

    test('restored onto another phone: placeholder, then a re-download repairs it',
        () async {
      final built = build();
      await built.service.download(paper(PaperAccess.paid));
      final before = await questions().getAll();

      // The database came over in a backup; this phone's Keystore never had
      // the key.
      wrapper.lost = true;
      final restored = build();
      final unreadable = await restored.questions.getAll();
      expect(unreadable.every(
              (q) => q.prompt == QuestionLocalDataSource.unreadablePrompt),
          isTrue);
      expect(
          await restored.questions.isPackReadable(before.first.sourcePackId),
          isFalse);

      // Same version: not skipped as installed, re-sealed with the new key.
      final again = await restored.service.download(paper(PaperAccess.paid));
      expect(again.isSuccess, isTrue);
      expect(network.downloadRequests, hasLength(2));
      final repaired = await restored.questions.getAll();
      expect(repaired.map((q) => q.prompt), before.map((q) => q.prompt));
      expect(repaired.map((q) => q.id), before.map((q) => q.id),
          reason: 'attempts keep pointing at the same rows');
    });

    test('a readable installed paper is still not downloaded twice', () async {
      final built = build();
      await built.service.download(paper(PaperAccess.paid));
      final again = await built.service.download(paper(PaperAccess.paid));
      expect(again.alreadyInstalled, isTrue);
      expect(network.downloadRequests, hasLength(1));
    });

    test('an interrupted paid download installs nothing and records no tier',
        () async {
      network.dropAfterBytes = 20;
      final result = await build().service.download(paper(PaperAccess.paid));
      expect(result.isSuccess, isFalse);
      expect(await database.select(database.questions).get(), isEmpty);
      expect(await database.select(database.packAccessTiers).get(), isEmpty);
    });
  });
}

class _NoOpening extends ContentProtection {
  _NoOpening(super.db, super.wrapper);

  @override
  Future<ContentCipher?> cipher() =>
      throw StateError('protected content was opened');
}
