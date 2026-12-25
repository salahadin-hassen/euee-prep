import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/design/app_button.dart';
import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/streams/presentation/onboarding_screen.dart';

void main() {
  late db.AppDatabase database;
  setUp(() => database = db.AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  Widget screen({double textScale = 1}) => ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          allStreamsProvider.overrideWith((ref) async => const [
                StreamModel(id: 1, slug: 'natural_science'),
                StreamModel(id: 2, slug: 'social_science'),
              ]),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const OnboardingScreen(),
        ),
      );

  testWidgets('Continue waits for a choice, then only that stream is selected',
      (tester) async {
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    AppButton button() => tester.widget<AppButton>(find.byType(AppButton));
    expect(find.text('Choose your stream'), findsOneWidget);
    expect(button().onPressed, isNull);
    expect(find.textContaining(RegExp('^Physics, Chemistry, Biology, ')),
        findsOneWidget);
    expect(find.textContaining(RegExp('^Geography, History, Economics, ')),
        findsOneWidget);

    await tester.tap(find.text('Social Science'));
    await tester.pumpAndSettle();
    expect(button().onPressed, isNotNull);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(find.text('Natural Science'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(screen(textScale: 1.6));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Continue'), findsOneWidget);
  });
}
