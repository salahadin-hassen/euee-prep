import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/design/tokens.dart';
import 'package:euee_prep/features/practice/presentation/widgets/practice_app_bar.dart';

void main() {
  Widget bar({int seconds = 3909, bool shown = true, double textScale = 1}) =>
      MaterialApp(
        theme: buildAppTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Column(
          children: [
            PracticeAppBar(
              title: 'Mathematics 2016',
              currentIndex: 11,
              totalQuestions: 60,
              answeredCount: 8,
              onClose: () {},
              onOpenNavigator: () {},
              seconds: seconds,
              totalSeconds: 7200,
              isTimerShown: shown,
              onToggleTimer: () {},
              onFinish: () {},
            ),
          ],
        ),
      );

  testWidgets('the clock is smaller than the paper name', (tester) async {
    await tester.pumpWidget(bar());
    double size(String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;
    expect(size('1:05:09'), lessThan(size('Mathematics 2016')));
    expect(find.text('12 of 60'), findsOneWidget);
  });

  testWidgets('hiding the clock keeps the name and shows the answers',
      (tester) async {
    await tester.pumpWidget(bar(shown: false));
    expect(find.text('Mathematics 2016'), findsOneWidget);
    expect(find.text('1:05:09'), findsNothing);
    expect(find.text('12 of 60, 8 answered'), findsOneWidget);
  });

  testWidgets('the clock still warns when time is short', (tester) async {
    Color? color(String t) =>
        tester.widget<Text>(find.text(t)).style!.color;
    await tester.pumpWidget(bar(seconds: 600));
    expect(color('10:00'), AppColors.colorAccent);
    await tester.pumpWidget(bar(seconds: 299));
    expect(color('04:59'), const Color(0xFFFF8F84));
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(bar(textScale: 1.6));
    expect(tester.takeException(), isNull);
  });
}
