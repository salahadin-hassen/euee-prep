import 'dart:convert';

import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/data/account_api.dart';
import 'package:euee_prep/features/account/presentation/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../exams/support/fakes.dart';

void main() {
  late AppDatabase database;
  late FakeNetworkClient network;
  late int done;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    network = FakeNetworkClient();
    done = 0;
  });
  tearDown(() => database.close());

  Widget screen({double textScale = 1}) => ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          accountApiProvider.overrideWithValue(
              AccountApi(network: network, baseUrl: 'https://studio.test')),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: SignUpScreen(onDone: () => done++),
        ),
      );

  Finder field(String name) => find.byKey(Key('account-$name'));
  EditableText password(WidgetTester tester) => tester.widget<EditableText>(
      find.descendant(
          of: field('password'), matching: find.byType(EditableText)));

  testWidgets('Skip goes on without asking the server anything',
      (tester) async {
    await tester.pumpWidget(screen());
    await tester.tap(find.byKey(const Key('sign-up-skip')));
    expect(done, 1);
    expect(network.sent, isEmpty);
  });

  testWidgets('says what is missing, one thing at a time, and sends nothing',
      (tester) async {
    await tester.pumpWidget(screen());
    Future<void> expectProblem(String text) async {
      await tester.tap(find.byKey(const Key('account-submit')));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
    }

    await expectProblem('Enter your name.');
    await tester.enterText(field('name'), 'Abebe');
    await tester.enterText(field('phone'), '0811223344');
    await expectProblem('Enter your phone number, for example 0911 223344.');
    await tester.enterText(field('phone'), '0711 223344');
    await tester.enterText(field('password'), '12345');
    await expectProblem('Choose a password of at least 6 characters.');
    expect(network.sent, isEmpty);
    expect(done, 0);
  });

  testWidgets('signs up with +251 in front of what was typed', (tester) async {
    Object? sent;
    network.routes['POST /api/account/signup'] = (_, body) {
      sent = body;
      return HttpResult(
          201,
          jsonEncode({
            'access_token': 'a',
            'refresh_token': 'r',
            'expires_in': 3600,
            'user': {'id': 'u'},
          }));
    };
    network.routes['GET /api/me/entitlements'] =
        (_, __) => const HttpResult(200, '{"entitlements":[]}');
    await tester.pumpWidget(screen());
    expect(find.text('+251'), findsOneWidget);
    await tester.enterText(field('name'), 'Abebe');
    await tester.enterText(field('phone'), '911223344');
    await tester.enterText(field('password'), 'secret-1');
    await tester.tap(find.byKey(const Key('account-submit')));
    await tester.pumpAndSettle();
    expect(sent,
        {'name': 'Abebe', 'phone': '+251911223344', 'password': 'secret-1'});
    expect(done, 1);
  });

  testWidgets('the eye shows and hides the password', (tester) async {
    await tester.pumpWidget(screen());
    expect(password(tester).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(password(tester).obscureText, isFalse);
  });

  testWidgets('signing in asks for no name; another phone is explained',
      (tester) async {
    network.routes['POST /api/account/signin'] =
        (_, __) => const HttpResult(403, '{"reason":"other_phone"}');
    await tester.pumpWidget(screen());
    await tester.tap(find.byKey(const Key('account-switch')));
    await tester.pumpAndSettle();
    expect(field('name'), findsNothing);
    await tester.enterText(field('phone'), '0911223344');
    await tester.enterText(field('password'), 'secret-1');
    await tester.tap(find.byKey(const Key('account-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('used on another phone'), findsOneWidget);
    expect(done, 0);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(screen(textScale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
