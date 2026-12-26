import 'package:euee_prep/core/navigation/app_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late IntroArt art;

  Future<void> open(
    WidgetTester tester, {
    required bool isFirst,
    bool reduceMotion = false,
  }) async {
    art = (await tester.runAsync<IntroArt?>(IntroArt.load))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [isFirstOpenProvider.overrideWith((ref) => isFirst)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
          home: AppIntro(art: art, child: const Text('Home')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  final intro = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is IntroPainter,
  );

  testWidgets('the first opening plays the long intro, then the app',
      (tester) async {
    await open(tester, isFirst: true);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(intro, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(intro, findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('later openings take one second', (tester) async {
    await open(tester, isFirst: false);
    expect(intro, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1050));
    await tester.pump();
    expect(intro, findsNothing);
  });

  testWidgets('a tap skips to the app', (tester) async {
    await open(tester, isFirst: true);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(intro, findsNothing);
  });

  testWidgets('reduced motion opens the app at once', (tester) async {
    await open(tester, isFirst: true, reduceMotion: true);
    expect(intro, findsNothing);
  });

  testWidgets('the horns are gold and the head is white', (tester) async {
    art = (await tester.runAsync<IntroArt?>(IntroArt.load))!;
    expect(art.at(0.25, 0.1), isNot(Colors.white));
    expect(art.at(0.6, 0.6), Colors.white);
    expect(art.at(0.99, 0.01), isNull);
  });
}
