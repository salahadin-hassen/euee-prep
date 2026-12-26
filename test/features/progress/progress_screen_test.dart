import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/practice/presentation/practice_screen.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/progress/presentation/paper_results_screen.dart';
import 'package:euee_prep/features/progress/presentation/progress_screen.dart';
import 'package:euee_prep/features/progress/presentation/widgets/weekly_trend.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../tool/demo_data.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase database;

  Future<void> open(WidgetTester tester, {double text = 1}) async {
    database = (await tester.runAsync(demoDatabase))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: ProgressScreen(onChooseSubject: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(database.close);
  }

  testWidgets('the trend compares this week with the one before',
      (tester) async {
    await open(tester);
    expect(find.text('This week: 78% right'), findsOneWidget);
    expect(find.text('Up 10 points on the week before'), findsOneWidget);
    await close(tester);
  });

  testWidgets('tapping a subject practises only its mistakes', (tester) async {
    await open(tester);
    await tester.scrollUntilVisible(find.text('Physics'), 200);
    await tester.ensureVisible(find.text('Physics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Physics'));
    await tester.pumpAndSettle();
    final practice = tester.widget<PracticeScreen>(find.byType(PracticeScreen));
    expect(practice.title, 'Physics mistakes');
    expect(practice.questions, hasLength(13));
    await close(tester);
  });

  testWidgets('two papers show, and the rest are one tap away', (tester) async {
    await open(tester);
    await tester.scrollUntilVisible(find.text('Biology 2016'), 300);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.byType(PaperResultCard), findsNWidgets(2));
    await tester.ensureVisible(find.text('See all 6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all 6'));
    await tester.pumpAndSettle();
    expect(find.byType(PaperResultsScreen), findsOneWidget);
    await tester.scrollUntilVisible(find.text('SAT 2016'), 300);
    await close(tester);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await open(tester, text: 1.6);
    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await close(tester);
  });

  Widget trend(List<(int, int, int)> weeks) => MaterialApp(
        home: WeeklyTrend(
          weeks: [
            for (final (ago, answered, correct) in weeks)
              StudyWeek(weeksAgo: ago, answered: answered, correct: correct),
          ],
        ),
      );

  testWidgets('a drop and a skipped week are said plainly', (tester) async {
    await tester.pumpWidget(trend([(2, 20, 14), (1, 3, 3), (0, 20, 13)]));
    expect(find.text('Down 5 points on 2 weeks ago'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
  });

  test('one week is not a trend', () {
    expect(
      WeeklyTrend.hasTrend(const [
        StudyWeek(weeksAgo: 1, answered: 4, correct: 4),
        StudyWeek(weeksAgo: 0, answered: 50, correct: 30),
      ]),
      isFalse,
    );
  });
}
