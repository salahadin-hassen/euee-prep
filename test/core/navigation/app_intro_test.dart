import 'dart:async';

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
    Future<void>? content,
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
          home: AppIntro(
            art: art,
            content: content == null
                ? null
                : FutureProvider<void>((ref) => content),
            child: const Text('Home'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  final intro = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is IntroPainter,
  );

  /// Frame by frame: one frame moves the intro on by 34 ms at most.
  Future<void> play(WidgetTester tester, int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('a frame that takes long holds the intro, not skips it',
      (tester) async {
    await open(tester, isFirst: true);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(intro, findsOneWidget);
    // The app is built once the logo stands, out of the way of the animation.
    expect(find.text('Home'), findsNothing);
    await play(tester, 1950);
    expect(intro, findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('the first opening plays the long intro, then the app',
      (tester) async {
    await open(tester, isFirst: true);
    await play(tester, 2600);
    expect(intro, findsOneWidget);
    await play(tester, 300);
    await tester.pump();
    expect(intro, findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('later openings are short', (tester) async {
    await open(tester, isFirst: false);
    expect(intro, findsOneWidget);
    await play(tester, 1080);
    await tester.pump();
    expect(intro, findsNothing);
  });

  testWidgets('the app comes in from the right and keeps its state',
      (tester) async {
    await open(tester, isFirst: true);
    await play(tester, 2000);
    final waiting = tester.element(find.text('Home'));
    await play(tester, 240);
    final early = tester.getTopLeft(find.text('Home')).dx;
    expect(early, greaterThan(0));
    await play(tester, 100);
    expect(tester.getTopLeft(find.text('Home')).dx, lessThan(early));
    await play(tester, 600);
    expect(tester.getTopLeft(find.text('Home')).dx, 0);
    expect(tester.element(find.text('Home')), same(waiting));
  });

  testWidgets('the app comes in once its content is there', (tester) async {
    final content = Completer<void>();
    await open(tester, isFirst: false, content: content.future);
    await play(tester, 1500);
    expect(intro, findsOneWidget);
    content.complete();
    await play(tester, 700);
    expect(intro, findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('content that never comes does not lock the app',
      (tester) async {
    await open(tester, isFirst: false, content: Completer<void>().future);
    await play(tester, 3200);
    expect(intro, findsNothing);
  });

  testWidgets('a tap skips to the app', (tester) async {
    await open(tester, isFirst: true);
    await play(tester, 300);
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    await play(tester, 680);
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
