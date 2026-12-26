import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/data/account_api.dart';
import 'package:euee_prep/features/account/presentation/unlock_screen.dart';
import 'package:euee_prep/features/content/data/local_data_sources/exam_local_data_source.dart';
import 'package:euee_prep/features/content/data/local_data_sources/question_local_data_source.dart';
import 'package:euee_prep/features/content/data/repositories/exam_repository_impl.dart';
import 'package:euee_prep/features/content/data/repositories/question_repository_impl.dart';
import 'package:euee_prep/features/content/domain/models/exam.dart';
import 'package:euee_prep/features/content/domain/models/question.dart';
import 'package:euee_prep/features/exams/data/remote_data_sources/published_paper_remote_data_source.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:euee_prep/features/exams/domain/services/paper_download_service.dart';
import 'package:euee_prep/features/practice/presentation/practice_launcher.dart';
import 'package:euee_prep/features/practice/presentation/practice_screen.dart';
import 'package:euee_prep/features/streams/data/local_data_sources/stream_local_data_source.dart';
import 'package:euee_prep/features/streams/data/repositories/stream_repository_impl.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/subjects/data/local_data_sources/subject_local_data_source.dart';
import 'package:euee_prep/features/subjects/data/repositories/subject_repository_impl.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/presentation/subject_detail_screen.dart';

/// Locked papers (Decision 046): marked, never downloaded or opened, and not
/// reachable through any other way in.
class _Remote implements PublishedPaperRemoteDataSource {
  _Remote(this.papers);
  final List<PublishedPaper> papers;

  @override
  Future<List<PublishedPaper>> fetch({
    String? stream,
    String? subjectSlug,
    int? year,
  }) async =>
      papers;
}

class _NoDownloads implements PaperDownloadService {
  final requested = <String>[];

  @override
  Future<PaperDownloadResult> download(
    PublishedPaper paper, {
    void Function(PaperDownloadProgress progress)? onProgress,
  }) async {
    requested.add(paper.packId);
    return PaperDownloadResult.failed(PaperDownloadFailure.network, 'offline');
  }
}

PublishedPaper _paper(int year, PaperAccess access, {String? packId}) =>
    PublishedPaper(
      packId: packId ?? 'bio-$year',
      subjectSlug: 'biology',
      subjectTitle: 'Biology',
      stream: 'natural_science',
      year: year,
      title: 'Biology $year',
      questionCount: 3,
      packVersion: '1.0.0',
      sizeBytes: 1024,
      storagePath: 'bio-$year/1.0.0.zip',
      publishedAt: '2026-01-01T00:00:00Z',
      minimumAppVersion: '0.0.0',
      updatedAt: '2026-01-01T00:00:00Z',
      downloadUrl: 'https://studio.test/api/papers/bio-$year/1.0.0/download',
      access: access,
    );

const _offer = ProductOffer(
  productId: 'all_papers_lifetime',
  title: 'All papers, lifetime access',
  available: false,
);

void main() {
  late db.AppDatabase database;
  late _NoDownloads downloads;

  setUp(() async {
    database = db.AppDatabase.forTesting(NativeDatabase.memory());
    downloads = _NoDownloads();
    await StreamRepositoryImpl(StreamLocalDataSource(database))
        .insert(const StreamModel(id: 1, slug: 'natural_science'));
    await SubjectRepositoryImpl(SubjectLocalDataSource(database)).insert(
        const Subject(id: 1, streamId: 1, slug: 'biology', title: 'Biology'));
    await database.setSetting('preferred_stream_id', '1');
  });
  tearDown(() => database.close());

  /// An installed paper, with the tier it had when it was downloaded.
  Future<Exam> install(int year, String? tier) async {
    final source = 'bio-$year#1.0.0';
    await database.into(database.contentPacks).insert(
          db.ContentPacksCompanion.insert(
            id: source,
            packKey: 'bio-$year',
            subjectId: 1,
            packVersion: '1.0.0',
            schemaVersion: '3.0.0',
            generatedAt: '2026-01-01T00:00:00Z',
            checksum: 'sha256:x',
            minimumAppVersion: '0.0.0',
            importedAt: '2026-01-01T00:00:00Z',
          ),
        );
    if (tier != null) {
      await database.into(database.packAccessTiers).insert(
          db.PackAccessTiersCompanion.insert(
              packId: 'bio-$year', tier: tier, recordedAt: 'now'));
    }
    final questions = QuestionRepositoryImpl(QuestionLocalDataSource(database));
    final ids = <int>[];
    for (var i = 1; i <= 3; i++) {
      final q = await questions.insert(Question(
        id: year * 10 + i,
        sourcePackId: source,
        packLocalId: 'q$i',
        prompt: 'Question $year/$i',
        choicesJson: '["a", "b", "c", "d"]',
        correctChoiceIndex: 0,
        topicIds: const [],
      ));
      ids.add(q.id);
    }
    return ExamRepositoryImpl(ExamLocalDataSource(database)).insert(Exam(
      id: year,
      sourcePackId: source,
      packLocalId: 'paper',
      subjectId: 1,
      examYearEc: year,
      questionIds: ids,
    ));
  }

  /// A signed-in account whose cached entitlement says it owns the unlock.
  Future<void> unlock() async {
    await database.into(database.accountSessions).insert(
        db.AccountSessionsCompanion.insert(
            userId: 'user-a', refreshToken: 'rt', signedInAt: 'now'));
    await database.into(database.accountEntitlements).insert(
        db.AccountEntitlementsCompanion.insert(
            userId: 'user-a',
            productId: 'all_papers_lifetime',
            status: 'active',
            grantedAt: 'now',
            syncedAt: 'now'));
  }

  List<Override> overrides(List<PublishedPaper> papers) => [
        databaseProvider.overrideWithValue(database),
        publishedPaperRemoteDataSourceProvider
            .overrideWithValue(_Remote(papers)),
        paperDownloadServiceProvider.overrideWithValue(downloads),
        productOfferProvider.overrideWith((ref) async => _offer),
      ];

  Widget detail(List<PublishedPaper> papers) => ProviderScope(
        overrides: overrides(papers),
        child: const MaterialApp(
          home: SubjectDetailScreen(
            subjectId: 1,
            subjectName: 'Biology',
            subjectSlug: 'biology',
            streamId: 1,
          ),
        ),
      );

  group('paper list', () {
    testWidgets('a free paper is marked Free and downloads without an account',
        (tester) async {
      await tester.pumpWidget(detail([_paper(2016, PaperAccess.trial)]));
      await tester.pumpAndSettle();
      expect(find.text('Free'), findsOneWidget);
      await tester.tap(find.text('Download paper'));
      await tester.pumpAndSettle();
      expect(downloads.requested, ['bio-2016']);
    });

    testWidgets('a paid paper is Locked and offers the unlock, not a download',
        (tester) async {
      await tester.pumpWidget(detail([_paper(2017, PaperAccess.paid)]));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Locked')), findsOneWidget);
      expect(find.text('Download paper'), findsNothing);
      expect(find.text('1 paper is locked'), findsOneWidget);

      await tester.tap(find.text('Unlock every paper'));
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsOneWidget);
      expect(find.text('Buying is not open yet'), findsNothing,
          reason: 'signed out: the screen asks for sign-in first');
      expect(find.text('Email me a code'), findsOneWidget);
      expect(downloads.requested, isEmpty);
    });

    testWidgets('Download all skips locked papers', (tester) async {
      await tester.pumpWidget(detail([
        _paper(2016, PaperAccess.trial),
        _paper(2015, PaperAccess.open),
        _paper(2017, PaperAccess.paid),
      ]));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Download all 2 papers'));
      await tester.pumpAndSettle();
      expect(downloads.requested, isNot(contains('bio-2017')));
    });

    testWidgets('with the unlock, a paid paper downloads like any other',
        (tester) async {
      await unlock();
      await tester.pumpWidget(detail([_paper(2017, PaperAccess.paid)]));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Locked')), findsNothing);
      await tester.tap(find.text('Download paper'));
      await tester.pumpAndSettle();
      expect(downloads.requested, ['bio-2017']);
    });

    testWidgets('an installed paid paper is locked after signing out',
        (tester) async {
      await install(2017, 'paid');
      await tester.pumpWidget(detail([_paper(2017, PaperAccess.paid)]));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Locked')), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      await tester.tap(find.text('2017'));
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsOneWidget);
      expect(find.byType(PracticeScreen), findsNothing);
    });

    testWidgets('a paid paper made free again (or tiers switched off) reopens',
        (tester) async {
      final exam = await install(2017, 'paid');
      await tester.pumpWidget(detail([_paper(2017, PaperAccess.open)]));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Locked')), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      final row = await (database.select(database.packAccessTiers)
            ..where((t) => t.packId.equals('bio-2017')))
          .getSingle();
      expect(row.tier, 'open');
      expect(exam.id, 2017);
    });

    testWidgets('a paper downloaded while it was free keeps opening',
        (tester) async {
      await install(2014, null);
      await tester.pumpWidget(detail([_paper(2014, PaperAccess.paid)]));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Locked')), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Update'), findsNothing);
    });
  });

  group('every other way in', () {
    late List<int> loaded;

    Widget launcher(Future<void> Function(BuildContext, WidgetRef) go) =>
        ProviderScope(
          overrides: overrides(const []),
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: TextButton(
                  onPressed: () => go(context, ref),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        );

    testWidgets('a timed exam on a locked paper opens the unlock instead',
        (tester) async {
      final exam = await install(2017, 'paid');
      await tester.pumpWidget(launcher((context, ref) =>
          openTimedExam(context, ref, exam: exam, subjectName: 'Biology')));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsOneWidget);
      expect(find.byType(PracticeScreen), findsNothing);
    });

    testWidgets('a timed exam on a free paper opens', (tester) async {
      final exam = await install(2016, 'trial');
      await tester.pumpWidget(launcher((context, ref) =>
          openTimedExam(context, ref, exam: exam, subjectName: 'Biology')));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byType(PracticeScreen), findsOneWidget);
    });

    testWidgets('saved questions and mistakes leave out locked papers',
        (tester) async {
      final free = await install(2016, 'trial');
      final paid = await install(2017, 'paid');
      await tester.pumpWidget(launcher((context, ref) async {
        final overview = await ref.read(studyOverviewProvider(1).future);
        final set = await loadQuestionSet(
            ref, [...free.questionIds, ...paid.questionIds], overview);
        loaded = [for (final q in set) q.dbQuestionId];
      }));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(loaded, free.questionIds);
    });

    testWidgets('with the unlock, saved questions include paid papers',
        (tester) async {
      await unlock();
      final free = await install(2016, 'trial');
      final paid = await install(2017, 'paid');
      await tester.pumpWidget(launcher((context, ref) async {
        final overview = await ref.read(studyOverviewProvider(1).future);
        final set = await loadQuestionSet(
            ref, [...free.questionIds, ...paid.questionIds], overview);
        loaded = [for (final q in set) q.dbQuestionId];
      }));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(loaded, [...free.questionIds, ...paid.questionIds]);
    });
  });
}
