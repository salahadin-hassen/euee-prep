import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/core/security/content_protection.dart';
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
import 'package:euee_prep/features/progress/data/local_data_sources/attempt_local_data_source.dart';
import 'package:euee_prep/features/progress/data/repositories/attempt_repository_impl.dart';
import 'package:euee_prep/features/progress/data/saved_questions.dart';
import 'package:euee_prep/features/progress/data/study_store.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/progress/domain/models/exam_result.dart';
import 'package:euee_prep/features/streams/data/local_data_sources/stream_local_data_source.dart';
import 'package:euee_prep/features/streams/data/repositories/stream_repository_impl.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/subjects/data/local_data_sources/subject_local_data_source.dart';
import 'package:euee_prep/features/subjects/data/repositories/subject_repository_impl.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/presentation/subject_detail_screen.dart';

import '../exams/support/fakes.dart';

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

  /// Set to keep downloads running until it completes.
  Completer<void>? gate;

  @override
  Future<PaperDownloadResult> download(
    PublishedPaper paper, {
    void Function(PaperDownloadProgress progress)? onProgress,
  }) async {
    requested.add(paper.packId);
    await gate?.future;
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
  Future<Exam> install(
    int year,
    String? tier, {
    String version = '1.0.0',
    QuestionLocalDataSource? sealed,
  }) async {
    final source = 'bio-$year#$version';
    final offset = version == '1.0.0' ? 0 : 100000;
    await database.into(database.contentPacks).insert(
          db.ContentPacksCompanion.insert(
            id: source,
            packKey: 'bio-$year',
            subjectId: 1,
            packVersion: version,
            schemaVersion: '3.0.0',
            generatedAt: '2026-01-01T00:00:00Z',
            checksum: 'sha256:x',
            minimumAppVersion: '0.0.0',
            importedAt: '2026-01-01T00:00:00Z',
          ),
        );
    if (tier != null && offset == 0) {
      await database.into(database.packAccessTiers).insert(
          db.PackAccessTiersCompanion.insert(
              packId: 'bio-$year', tier: tier, recordedAt: 'now'));
    }
    final questions = QuestionRepositoryImpl(
        sealed ?? QuestionLocalDataSource(database));
    final ids = <int>[];
    for (var i = 1; i <= 3; i++) {
      final q = await questions.insert(Question(
        id: offset + year * 10 + i,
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
      id: offset + year,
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
    testWidgets('a paper practised after its timed exam still shows the exam',
        (tester) async {
      final exam = await install(2016, 'trial');
      final store = StudyStore(database);
      final attempts =
          AttemptRepositoryImpl(AttemptLocalDataSource(database));
      Attempt answer(int i, int choice, String mode) => Attempt(
            id: 0,
            questionId: exam.questionIds[i],
            selectedChoiceIndex: choice,
            isCorrect: choice == 0,
            attemptedAt: '2026-05-01T09:00:00Z',
            mode: mode,
            subjectId: 1,
            examId: exam.id,
          );
      await store.recordAnswers(attempts, [answer(0, 0, 'simulation')],
          newRunOf: exam.id,
          examResult: ExamResult(
            examId: exam.id,
            handedInAt: '2026-05-01T09:00:00Z',
            answers: {exam.questionIds[0]: 0},
            correct: 1,
            total: 3,
            secondsUsed: 60,
          ));
      await store.recordAnswers(attempts, [answer(1, 0, 'practice')]);

      await tester.pumpWidget(detail([_paper(2016, PaperAccess.trial)]));
      await tester.pumpAndSettle();
      expect(find.text('Last exam'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);

      await tester.tap(find.text('Last exam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last timed exam'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 correct'), findsOneWidget);
      expect(find.text('2 not answered'), findsOneWidget);
    });

    testWidgets('a free paper is offered to try and downloads without an account',
        (tester) async {
      await tester.pumpWidget(detail([_paper(2016, PaperAccess.trial)]));
      await tester.pumpAndSettle();
      expect(find.text('Free to try'), findsOneWidget);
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

      await tester.tap(find.text('Unlock everything'));
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsOneWidget);
      expect(find.text('Sign Up'), findsOneWidget);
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

  group('one download at a time', () {
    test('a second tap joins the first; another paper has to wait', () async {
      final container = ProviderContainer(overrides: overrides(const []));
      addTearDown(container.dispose);
      final controller = container.read(paperDownloadControllerProvider.notifier);
      final gate = downloads.gate = Completer<void>();
      final a = _paper(2016, PaperAccess.trial);
      final b = _paper(2015, PaperAccess.trial);

      final first = controller.download(a);
      final again = controller.download(a);
      expect(await controller.download(b), isNull);
      await controller.downloadAll([b]);
      await pumpEventQueue();
      expect(downloads.requested, ['bio-2016']);

      gate.complete();
      expect(await again, same(await first));
      await controller.download(b);
      expect(downloads.requested, ['bio-2016', 'bio-2015']);
    });
  });

  testWidgets('a paper this phone cannot read offers a new download',
      (tester) async {
    final wrapper = FakeKeyWrapper();
    final container = ProviderContainer(overrides: [
      ...overrides([_paper(2016, PaperAccess.trial)]),
      contentProtectionProvider
          .overrideWithValue(ContentProtection(database, wrapper)),
    ]);
    addTearDown(container.dispose);
    await install(2016, 'trial',
        sealed: QuestionLocalDataSource(database,
            protection: ContentProtection(database, wrapper)));
    // The data moved to another phone: its key did not come with it.
    wrapper.lost = true;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: SubjectDetailScreen(
          subjectId: 1,
          subjectName: 'Biology',
          subjectSlug: 'biology',
          streamId: 1,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsNothing);
    await tester.tap(find.text('Download again'));
    await tester.pumpAndSettle();
    expect(downloads.requested, ['bio-2016']);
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

    testWidgets('a paper downloaded while nothing was paid opens in practice',
        (tester) async {
      await install(2016, 'open');
      await tester.pumpWidget(launcher((context, ref) async {
        final overview = await ref.read(studyOverviewProvider(1).future);
        if (context.mounted) {
          await openPaperPractice(context, ref, overview.papers.single);
        }
      }));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsNothing);
      expect(find.byType(PracticeScreen), findsOneWidget);
    });

    testWidgets('mistakes of locked papers do not crowd out open ones',
        (tester) async {
      final free = await install(2016, 'trial');
      final paid = await install(2017, 'paid');
      final answers =
          AttemptRepositoryImpl(AttemptLocalDataSource(database));
      Future<void> wrong(int question, Exam exam) => answers.insert(Attempt(
            id: 0,
            questionId: question,
            selectedChoiceIndex: 1,
            isCorrect: false,
            attemptedAt: '2026-01-01T00:00:00Z',
            examId: exam.id,
          ));
      Future<void> go(BuildContext context, WidgetRef ref) async {
        ref.invalidate(studyOverviewProvider(1));
        final overview = await ref.read(studyOverviewProvider(1).future);
        if (context.mounted) await openMistakes(context, ref, overview);
      }

      await wrong(paid.questionIds.first, paid);
      await tester.pumpWidget(launcher(go));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsOneWidget,
          reason: 'only locked ones: say so, not nothing');

      await tester.pageBack();
      await tester.pumpAndSettle();
      await wrong(free.questionIds.first, free);
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      final screen =
          tester.widget<PracticeScreen>(find.byType(PracticeScreen));
      expect(screen.questions.single.dbQuestionId, free.questionIds.first);
    });
  });

  group('an exam that was interrupted', () {
    late Exam biology2016;

    ExamDraft draft(Exam exam) => ExamDraft(
          examId: exam.id,
          startedAt: DateTime.now(),
          deadline: DateTime.now().add(const Duration(minutes: 30)),
          currentIndex: 0,
          answers: {exam.questionIds.first: 2},
          flaggedQuestionIds: const {},
        );

    Future<void> openExam(WidgetTester tester, Exam exam) async {
      await tester.pumpWidget(ProviderScope(
        overrides: overrides(const []),
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => openTimedExam(context, ref,
                    exam: exam, subjectName: 'Biology'),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    setUp(() async => biology2016 = await install(2016, 'trial'));

    testWidgets('is offered again on the same paper', (tester) async {
      final store = StudyStore(database);
      await store.setExamDraft(draft(biology2016));
      await openExam(tester, biology2016);
      expect(find.byType(PracticeScreen), findsNothing);
      await tester.tap(find.text('Carry on'));
      await tester.pumpAndSettle();
      expect(tester.widget<PracticeScreen>(find.byType(PracticeScreen)).draft,
          isNotNull);
      expect((await store.examDraft())!.answers, hasLength(1));
    });

    testWidgets('aside, practice comes back with the answers already given',
        (tester) async {
      await AttemptRepositoryImpl(AttemptLocalDataSource(database)).insert(
        Attempt(
          id: 0,
          questionId: biology2016.questionIds.first,
          selectedChoiceIndex: 2,
          isCorrect: false,
          attemptedAt: '2026-01-01T00:00:00Z',
          mode: 'practice',
          subjectId: 1,
          examId: biology2016.id,
        ),
      );
      await tester.pumpWidget(ProviderScope(
        overrides: overrides(const []),
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () async => openPaperPractice(
                  context,
                  ref,
                  (await ref.read(studyOverviewProvider(1).future))
                      .papers
                      .single,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      final screen =
          tester.widget<PracticeScreen>(find.byType(PracticeScreen));
      expect(
        screen.initialStates!.map((s) => (s.selectedIndex, s.isSubmitted)),
        [(2, true), (null, false), (null, false)],
      );
      expect(screen.initialIndex, 1);
      expect(screen.startsNewRun, isFalse);
    });

    testWidgets('is kept until the student agrees to lose it', (tester) async {
      final store = StudyStore(database);
      final other = await install(2015, 'trial');
      await store.setExamDraft(draft(biology2016));
      await openExam(tester, other);
      expect(find.textContaining('Biology 2016 has 1 answer'), findsOneWidget);
      await tester.tap(find.text('Go back'));
      await tester.pumpAndSettle();
      expect(find.byType(PracticeScreen), findsNothing);
      expect((await store.examDraft())!.examId, biology2016.id);

      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start this one'));
      await tester.pumpAndSettle();
      expect((await store.examDraft())!.examId, other.id);
    });

    testWidgets('follows its paper into an update, as saved questions do',
        (tester) async {
      final store = StudyStore(database);
      await store.setExamDraft(draft(biology2016));
      await store.setSaved(biology2016.questionIds.first, saved: true);
      final updated = await install(2016, 'trial', version: '1.0.1');
      final container = ProviderContainer(overrides: overrides(const []));
      addTearDown(container.dispose);

      final moved = (await container.read(examDraftProvider.future))!;
      expect(moved.examId, updated.id);
      expect(moved.answers, {updated.questionIds.first: 2});

      final saved = await container.read(savedQuestionIdsProvider.future);
      expect(saved, [updated.questionIds.first]);
      await removeSavedQuestion(store,
          await container.read(versionAliasesProvider.future), saved.single);
      expect(await store.savedQuestionIds(), isEmpty);
    });
  });
}
