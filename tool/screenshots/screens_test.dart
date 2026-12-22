// Walks through the whole app and saves a picture of each screen, at three
// sizes: run tool/screenshots/run.sh. Needs the published pack JSON files.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/exams/data/remote_data_sources/published_paper_remote_data_source.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/subjects/presentation/subject_list_screen.dart';
import 'package:euee_prep/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Remote implements PublishedPaperRemoteDataSource {
  bool fail = false;
  @override
  Future<List<PublishedPaper>> fetch({String? stream, String? subjectSlug, int? year}) async {
    if (fail) throw Exception('offline');
    return [
      for (final s in ['english', 'mathematics', 'sat', 'physics', 'chemistry', 'biology'])
        for (var y = 2014; y <= 2018; y++)
          PublishedPaper(
            packId: '$s-$y-natural_science', subjectSlug: s, subjectTitle: s, stream: 'natural_science',
            year: y, title: '$s $y', questionCount: 60 + y % 5, packVersion: '1.0.0', sizeBytes: 38000 + y * 7,
            storagePath: 'x', publishedAt: '2026-01-01T00:00:00Z', minimumAppVersion: '1.0.0',
            updatedAt: '2026-01-01T00:00:00Z', downloadUrl: 'https://x/y.zip'),
    ];
  }
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  for (final (name, path) in [
    ('HankenGrotesk', 'assets/fonts/HankenGrotesk.ttf'),
    ('STIXTwoText', 'assets/fonts/STIXTwoText.ttf'),
    ('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
  ]) {
    final loader = FontLoader(name)
      ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  final out = Platform.environment['OUT']!;
  final packs = Platform.environment['PACKS']!;
  final key = GlobalKey();

  for (final (tag, size, scale) in [('', const Size(390, 844), 1.0), ('small-', const Size(320, 640), 1.0), ('big-', const Size(360, 720), 1.6)]) {
    testWidgets('screens $tag', (tester) async {
      await tester.runAsync(_fonts);
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      final database = db.AppDatabase.forTesting(NativeDatabase.memory());
      final remote = _Remote();
      final container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(database),
        publishedPaperRemoteDataSourceProvider.overrideWithValue(remote),
      ]);

      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
          await tester.pump(const Duration(milliseconds: 250));
        }
      }

      Future<void> shot(String name) async {
        await settle();
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$out/$tag$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      Future<void> tap(Finder f) async {
        for (final dy in [for (var i = 0; i < 6; i++) -220.0, for (var i = 0; i < 12; i++) 220.0]) {
          if (f.evaluate().isNotEmpty) break;
          await tester.drag(find.byType(Scrollable).hitTestable().last, Offset(0, dy), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.ensureVisible(f.first);
        await tester.pump();
        await tester.tap(f.first);
        await settle();
      }

      // A paper's card shows its year, as does its tab when there are several.
      Future<void> openPaper(int year) async {
        await tap(find.text('$year').first);
        if (find.text('Timed exam').evaluate().isEmpty) {
          await tap(find.text('$year').last);
        }
      }

      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: UncontrolledProviderScope(container: container, child: const EueePrepApp()),
      ));
      await shot('01-onboarding');
      await tap(find.text('Natural Science'));
      await shot('02-onboarding-picked');
      await tap(find.text('Continue'));
      await shot('03-home-new');
      await tap(find.text('Progress'));
      await shot('04-progress-empty');

      await tester.runAsync(() async {
        for (final f in ['biology-2017', 'biology-2016', 'physics-2018', 'chemistry-2016', 'sat-natural-2017', 'english-natural-2017', 'maths-natural-2016']) {
          final file = File('$packs/$f.json');
          if (!file.existsSync()) continue;
          final r = await container.read(contentImportServiceProvider).import(file.readAsStringSync());
          if (!r.isSuccess) debugPrint('$f ${r.issues.map((i) => i.message)}');
        }
        final exams = await container.read(examRepositoryProvider).getAll();
        final attempts = container.read(attemptRepositoryProvider);
        Future<void> answer(int exam, int n, int wrongEvery) async {
          final e = exams[exam];
          final qs = {for (final q in await container.read(questionRepositoryProvider).getByIds(e.questionIds)) q.id: q};
          for (var i = 0; i < n && i < e.questionIds.length; i++) {
            final q = qs[e.questionIds[i]]!;
            final wrong = i % wrongEvery == 1;
            await attempts.insert(Attempt(id: 0, questionId: q.id,
              selectedChoiceIndex: wrong ? (q.correctChoiceIndex + 1) % 4 : q.correctChoiceIndex, isCorrect: !wrong,
              attemptedAt: DateTime.now().toUtc().toIso8601String(), mode: 'practice', subjectId: e.subjectId, examId: e.id));
          }
        }
        await answer(1, 200, 4);
        await answer(2, 18, 3);
        await answer(0, 23, 5);
        await container.read(studyStoreProvider).setSaved(exams[0].questionIds[4], saved: true);
        await container.read(studyStoreProvider).setSaved(exams[2].questionIds[8], saved: true);
      });
      container.read(studyRevisionProvider.notifier).state++;
      await shot('05-progress');
      await tester.drag(find.byType(ListView).hitTestable().first, const Offset(0, -500));
      await shot('06-progress-down');
      await tap(find.text('Home'));
      await shot('07-home');
      await tester.drag(find.byType(ListView).hitTestable().first, const Offset(0, -500));
      await shot('08-home-down');
      await tap(find.text('Subjects'));
      await shot('09-subjects');
      await tap(find.text('More'));
      await shot('09b-more');
      await tap(find.byTooltip('Menu').hitTestable());
      await shot('10-menu');
      await tap(find.text('Settings'));
      await shot('10b-settings');
      await tap(find.byTooltip('Back'));
      await tap(find.text('Subjects'));
      await tap(find.descendant(of: find.byType(SubjectListScreen), matching: find.text('Biology')));
      await shot('11-detail');
      await openPaper(2016);
      await shot('12-sheet-done');
      await tap(find.text('See results'));
      await shot('13-results');
      await tap(find.bySemanticsLabel(RegExp('Question 2, wrong')));
      await shot('14-review');
      await tap(find.byTooltip('Back'));
      await tap(find.byTooltip('Close'));
      await openPaper(2017);
      await shot('15-sheet-progress');
      await tap(find.text('Continue practice'));
      await shot('16-practice');
      await tap(find.bySemanticsLabel(RegExp('^Option B')).hitTestable());
      await shot('17-practice-picked');
      await tap(find.text('Check answer'));
      await shot('18-practice-checked');
      await tap(find.byTooltip('Question navigator'));
      await shot('19-navigator');
      await tap(find.text('Finish practice'));
      await shot('20-finish');
      await tap(find.text('Keep going'));
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 500));
      await shot('20b-scrolled-up');
      await tap(find.byTooltip('Close'));
      await openPaper(2016);
      await tap(find.text('Timed exam'));
      await tap(find.bySemanticsLabel(RegExp('^Option C')).hitTestable());
      await tap(find.byTooltip('Flag for later').hitTestable());
      await shot('21-exam');
      await tap(find.byTooltip('Question navigator'));
      await shot('21b-exam-navigator');
      await tap(find.text('Review and hand in').hitTestable());
      await shot('22-exam-review');
      await tap(find.text('Hand in exam'));
      await shot('23-exam-results');
      await tap(find.textContaining('you missed'));
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -420));
      await shot('24-question');
      await tap(find.byTooltip('Close'));
      await tap(find.byTooltip('Back'));
      await tap(find.text('Subjects'));
      await tap(find.descendant(of: find.byType(SubjectListScreen), matching: find.text('English')));
      await openPaper(2017);
      await tap(find.text('Start practice'));
      await shot('25-passage');
      await tap(find.byTooltip('Close'));
      await tap(find.byTooltip('Back'));
      await tap(find.descendant(of: find.byType(SubjectListScreen), matching: find.text('Physics')));
      await openPaper(2018);
      await tap(find.text('Start again'));
      for (var i = 0; i < 80 && find.bySemanticsLabel('Figure for this question').hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -300));
        await tester.pump();
      }
      await shot('26-figure');
      await tap(find.byTooltip('Close'));
      await tap(find.byTooltip('Back'));
      await tap(find.text('Progress'));
      await tap(find.text('Saved questions'));
      await shot('27-saved');
      await tap(find.byTooltip('Back'));
      await tap(find.byTooltip('Menu').hitTestable());
      await tap(find.text('Privacy'));
      await shot('28-privacy');
      await tap(find.byTooltip('Back'));
      remote.fail = true;
      container.invalidate(publishedPapersProvider);
      await tap(find.text('Subjects'));
      await tap(find.descendant(of: find.byType(SubjectListScreen), matching: find.text('Biology')));
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await shot('29-offline');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      container.dispose();
      await database.close();
    });
  }
}
