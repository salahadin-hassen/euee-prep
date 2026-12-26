import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/content/data/local_data_sources/exam_local_data_source.dart';
import 'package:euee_prep/features/content/data/local_data_sources/question_local_data_source.dart';
import 'package:euee_prep/features/content/data/repositories/exam_repository_impl.dart';
import 'package:euee_prep/features/content/data/repositories/question_repository_impl.dart';
import 'package:euee_prep/features/content/domain/models/content_pack.dart';
import 'package:euee_prep/features/content/domain/models/exam.dart';
import 'package:euee_prep/features/content/domain/models/question.dart';
import 'package:euee_prep/features/exams/data/paper_list_provider.dart';
import 'package:euee_prep/features/exams/data/remote_data_sources/published_paper_remote_data_source.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:euee_prep/features/exams/domain/services/paper_download_service.dart';
import 'package:euee_prep/features/streams/data/local_data_sources/stream_local_data_source.dart';
import 'package:euee_prep/features/streams/data/repositories/stream_repository_impl.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/subjects/data/chapter_index_provider.dart';
import 'package:euee_prep/features/subjects/data/local_data_sources/subject_local_data_source.dart';
import 'package:euee_prep/features/subjects/data/repositories/subject_repository_impl.dart';
import 'package:euee_prep/features/subjects/data/unit_note_provider.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/domain/models/chapter_index.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:euee_prep/features/subjects/presentation/subject_detail_screen.dart';

/// Catalog responses without a network; install status still comes from
/// the real repository reading the seeded `content_packs` rows.
class _FakeRemote implements PublishedPaperRemoteDataSource {
  _FakeRemote(this.papers, {this.fail = false});

  final List<PublishedPaper> papers;
  final bool fail;

  @override
  Future<List<PublishedPaper>> fetch({
    String? stream,
    String? subjectSlug,
    int? year,
  }) async {
    if (fail) throw Exception('catalog unreachable');
    return papers
        .where((paper) =>
            (stream == null || paper.stream == stream) &&
            (subjectSlug == null || paper.subjectSlug == subjectSlug) &&
            (year == null || paper.year == year))
        .toList();
  }
}

class _FakeDownloadService implements PaperDownloadService {
  _FakeDownloadService({this.fail = false});

  final bool fail;
  bool called = false;
  PublishedPaper? lastPaper;

  @override
  Future<PaperDownloadResult> download(
    PublishedPaper paper, {
    void Function(PaperDownloadProgress progress)? onProgress,
  }) async {
    called = true;
    lastPaper = paper;
    if (fail) {
      return PaperDownloadResult.failed(
        PaperDownloadFailure.network,
        'Connection failed',
      );
    }
    return PaperDownloadResult.installed(
      ContentPack(
        id: paper.packVersionId,
        packKey: paper.packId,
        subjectId: 1,
        packVersion: paper.packVersion,
        schemaVersion: '3.0.0',
        generatedAt: '2026-01-01T00:00:00Z',
        checksum: 'deadbeef',
        minimumAppVersion: '0.0.0',
        importedAt: '2026-01-01T00:00:00Z',
      ),
      alreadyInstalled: false,
    );
  }
}

PublishedPaper _paper({
  required String packId,
  required String packVersion,
}) =>
    PublishedPaper(
      packId: packId,
      subjectSlug: 'biology',
      subjectTitle: 'Biology',
      stream: 'natural_science',
      year: 2018,
      title: 'Biology 2018',
      questionCount: 50,
      packVersion: packVersion,
      sizeBytes: 1024,
      storagePath: 'biology-2018.zip',
      publishedAt: '2026-01-01T00:00:00Z',
      minimumAppVersion: '0.0.0',
      updatedAt: '2026-01-01T00:00:00Z',
      downloadUrl: 'https://example.com/biology-2018.zip',
    );

/// Biology with two units; the paper `bio-2018` asks 1 and 2 about them, 3
/// about neither.
final _index = ChapterIndex.fromJson(const {
  'units': {
    'biology': {
      '9': ['Cells'],
      '10': ['Plants'],
      '11': ['Enzymes'],
      '12': ['Microorganisms', 'Evolution'],
    },
  },
  'same_units': <String, dynamic>{},
  'papers': {'bio-2018': '12-1 9-1 x'},
});

void main() {
  late db.AppDatabase database;

  setUp(() async {
    database = db.AppDatabase.forTesting(NativeDatabase.memory());

    await StreamRepositoryImpl(StreamLocalDataSource(database)).insert(
      const StreamModel(id: 1, slug: 'natural_science'),
    );
    await SubjectRepositoryImpl(SubjectLocalDataSource(database)).insert(
      const Subject(id: 1, streamId: 1, slug: 'biology', title: 'Biology'),
    );
    await database.setSetting('preferred_stream_id', '1');
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> seedExam({required String sourcePackId}) async {
    // Exams reference a content_packs row (FK) — mirror the real
    // `{pack_id}#{pack_version}` local id written by the importer.
    await database.into(database.contentPacks).insert(
          db.ContentPacksCompanion.insert(
            id: sourcePackId,
            packKey: 'natural_science-biology',
            subjectId: 1,
            packVersion: sourcePackId.split('#').last,
            schemaVersion: '3.0.0',
            generatedAt: '2026-01-01T00:00:00Z',
            checksum: 'sha256:one',
            minimumAppVersion: '0.0.0',
            importedAt: '2026-01-01T00:00:00Z',
          ),
        );

    final questionRepo =
        QuestionRepositoryImpl(QuestionLocalDataSource(database));
    for (var i = 1; i <= 3; i++) {
      await questionRepo.insert(
        Question(
          id: i,
          sourcePackId: sourcePackId,
          packLocalId: 'q$i',
          prompt: 'Question $i',
          choicesJson: '["a", "b", "c", "d"]',
          correctChoiceIndex: 0,
          topicIds: const [],
        ),
      );
    }

    final examRepo = ExamRepositoryImpl(ExamLocalDataSource(database));
    await examRepo.insert(
      Exam(
        id: 1,
        sourcePackId: sourcePackId,
        packLocalId: 'paper-1',
        subjectId: 1,
        examYearEc: 2018,
        questionIds: const [1, 2, 3],
      ),
    );
  }

  Widget buildDetail({
    required _FakeRemote remote,
    required _FakeDownloadService service,
    ChapterIndex? index,
    List<PublishedPaper> builtIn = const [],
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        publishedPaperRemoteDataSourceProvider.overrideWithValue(remote),
        paperDownloadServiceProvider.overrideWithValue(service),
        paperListProvider.overrideWith((ref) => builtIn),
        chapterIndexProvider.overrideWith(
          (ref) =>
              index ??
              ChapterIndex.fromJson(const {
                'units': <String, dynamic>{},
                'same_units': <String, dynamic>{},
                'papers': <String, dynamic>{},
              }),
        ),
        sampleNotesProvider.overrideWith(
          (ref) => const {
            'biology': SubjectNotes({
              9: [
                UnitNote(
                  number: 1,
                  title: 'Cells',
                  sections: [
                    NoteSection('Cells', [NoteParagraph('All about cells')]),
                  ],
                ),
              ],
            }),
          },
        ),
      ],
      child: const MaterialApp(
        home: SubjectDetailScreen(
          subjectId: 1,
          subjectName: 'Biology',
          subjectSlug: 'biology',
          streamId: 1,
        ),
      ),
    );
  }

  testWidgets('shows Download for a published paper that is not installed',
      (tester) async {
    final remote = _FakeRemote([
      _paper(packId: 'bio-2018', packVersion: '1.0.0'),
    ]);

    await tester.pumpWidget(buildDetail(
      remote: remote,
      service: _FakeDownloadService(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('2018'), findsOneWidget);
    expect(find.text('Download paper'), findsOneWidget);
    expect(find.text('No papers available'), findsNothing);
  });

  testWidgets('tapping Download drives the download pipeline', (tester) async {
    final remote = _FakeRemote([
      _paper(packId: 'bio-2018', packVersion: '1.0.0'),
    ]);
    final service = _FakeDownloadService();

    await tester.pumpWidget(buildDetail(remote: remote, service: service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Download paper'));
    await tester.pumpAndSettle();

    expect(service.called, isTrue);
    expect(service.lastPaper?.packId, 'bio-2018');
  });

  testWidgets('an installed paper with a newer published version shows Update',
      (tester) async {
    await seedExam(sourcePackId: 'bio-2018#1.0.0');
    final remote = _FakeRemote([
      _paper(packId: 'bio-2018', packVersion: '2.0.0'),
    ]);

    await tester.pumpWidget(buildDetail(
      remote: remote,
      service: _FakeDownloadService(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Update'), findsOneWidget);
    expect(find.text('Download paper'), findsNothing);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('an installed paper at the published version shows Open',
      (tester) async {
    await seedExam(sourcePackId: 'bio-2018#1.0.0');
    final remote = _FakeRemote([
      _paper(packId: 'bio-2018', packVersion: '1.0.0'),
    ]);

    await tester.pumpWidget(buildDetail(
      remote: remote,
      service: _FakeDownloadService(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Download paper'), findsNothing);
    expect(find.text('Update'), findsNothing);
  });

  testWidgets('an installed paper can be started as a timed exam',
      (tester) async {
    await seedExam(sourcePackId: 'bio-2018#1.0.0');
    final remote = _FakeRemote([
      _paper(packId: 'bio-2018', packVersion: '1.0.0'),
    ]);

    await tester.pumpWidget(buildDetail(
      remote: remote,
      service: _FakeDownloadService(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Download paper'), findsNothing);
    expect(find.text('Update'), findsNothing);

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Start practice'), findsOneWidget);
    await tester.tap(find.text('Timed exam'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Question navigator'), findsOneWidget);
  });

  testWidgets('a failed download surfaces Retry without losing the row',
      (tester) async {
    final remote = _FakeRemote([
      _paper(packId: 'bio-2018', packVersion: '1.0.0'),
    ]);

    await tester.pumpWidget(buildDetail(
      remote: remote,
      service: _FakeDownloadService(fail: true),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Download paper'));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('2018'), findsOneWidget);
    expect(find.text('No papers available'), findsNothing);
  });

  testWidgets('falls back to local papers when the catalog is unreachable',
      (tester) async {
    await seedExam(sourcePackId: 'bio-2018#1.0.0');
    final remote = _FakeRemote(const [], fail: true);

    await tester.pumpWidget(buildDetail(
      remote: remote,
      service: _FakeDownloadService(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Start'), findsOneWidget);
    expect(find.text('No papers available'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without internet every paper is still listed', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The 2018 paper on the phone is the one the app's own list names too.
    await seedExam(sourcePackId: 'biology-2018-natural_science#1.0.0');
    PublishedPaper paper(int year, PaperAccess access, {String? round}) =>
        PublishedPaper(
          packId: 'biology-$year-natural_science${round ?? ''}',
          subjectSlug: 'biology',
          subjectTitle: 'Biology',
          stream: 'natural_science',
          year: year,
          title: 'Biology $year',
          questionCount: 100,
          packVersion: '1.0.0',
          sizeBytes: 1024,
          storagePath: '',
          publishedAt: '',
          minimumAppVersion: '1.0.0',
          updatedAt: '',
          downloadUrl: '',
          access: access,
        );
    final service = _FakeDownloadService();
    await tester.pumpWidget(buildDetail(
      remote: _FakeRemote(const [], fail: true),
      service: service,
      builtIn: [
        paper(2018, PaperAccess.paid),
        paper(2018, PaperAccess.paid, round: '-r3'),
        paper(2017, PaperAccess.paid),
        paper(2016, PaperAccess.trial),
      ],
    ));
    await tester.pumpAndSettle();

    expect(find.text('4 papers, 1 downloaded'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('2 papers are locked'), findsOneWidget);
    expect(find.text('E.C., round 3, 100 questions'), findsOneWidget);
    expect(
      find.text('Connect to the internet to download it.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Download paper'));
    await tester.pumpAndSettle();
    expect(service.called, isFalse);
  });

  group('textbook units', () {
    testWidgets('a year lists the units its paper asks about', (tester) async {
      await seedExam(sourcePackId: 'bio-2018#1.0.0');
      await tester.pumpWidget(buildDetail(
        remote: _FakeRemote(const []),
        service: _FakeDownloadService(),
        index: _index,
      ));
      await tester.pumpAndSettle();
      expect(find.text('By textbook unit'), findsNothing);

      await tester.tap(find.text('2018').first);
      await tester.pumpAndSettle();
      expect(find.text('By textbook unit'), findsOneWidget);
      expect(find.text('Microorganisms'), findsOneWidget);
      expect(find.text('Cells'), findsOneWidget);
      expect(find.text('Not in the new textbooks'), findsOneWidget);
      expect(find.text('Evolution'), findsNothing);

      await tester.ensureVisible(find.text('Cells'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cells'));
      await tester.pumpAndSettle();
      expect(find.text('Biology 2018 Grade 9 Unit 1'), findsOneWidget);
      expect(find.textContaining('Question 2'), findsWidgets);
      expect(find.textContaining('Question 1'), findsNothing);
    });

    testWidgets('Units shows all four grades, also those without questions',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      addTearDown(tester.view.reset);
      await seedExam(sourcePackId: 'bio-2018#1.0.0');
      await tester.pumpWidget(buildDetail(
        remote: _FakeRemote(const []),
        service: _FakeDownloadService(),
        index: _index,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Units'));
      await tester.pumpAndSettle();

      for (final grade in [9, 10, 11, 12]) {
        expect(find.text('Grade $grade'), findsOneWidget);
      }
      expect(find.text('1 question'), findsNWidgets(3));
      expect(find.text('No questions yet'), findsNWidgets(3));
      expect(find.text('Download paper'), findsNothing);
    });

    testWidgets('a unit with a note opens it, and it ends in its questions',
        (tester) async {
      await seedExam(sourcePackId: 'bio-2018#1.0.0');
      await tester.pumpWidget(buildDetail(
        remote: _FakeRemote(const []),
        service: _FakeDownloadService(),
        index: _index,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2018').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Read note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read note'));
      await tester.pumpAndSettle();
      expect(find.text('Biology, Grade 9, Unit 1'), findsOneWidget);
      expect(find.text('All about cells'), findsOneWidget);

      await tester.tap(find.text('Practise 1 question'));
      await tester.pumpAndSettle();
      expect(find.text('Biology Grade 9 Unit 1'), findsOneWidget);
    });

    testWidgets('a unit of a paper not on the phone downloads the paper',
        (tester) async {
      final service = _FakeDownloadService();
      await tester.pumpWidget(buildDetail(
        remote: _FakeRemote([
          _paper(packId: 'bio-2018', packVersion: '1.0.0'),
        ]),
        service: service,
        index: _index,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2018').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Microorganisms'));
      await tester.tap(find.text('Microorganisms'));
      await tester.pumpAndSettle();
      expect(service.lastPaper?.packId, 'bio-2018');
    });
  });
}
