import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/navigation/app_menu_drawer.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/domain/account_repository.dart';
import 'package:euee_prep/features/account/presentation/account_screen.dart';

AccountSummary _account({bool paid = false, bool expired = false}) =>
    AccountSummary(
      userId: 'u',
      phone: '+251911223344',
      hasLifetimeAccess: paid,
      needsSignIn: expired,
    );

void main() {
  late db.AppDatabase database;
  setUp(() => database = db.AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  Future<void> open(WidgetTester tester, AccountSummary? account,
      {Size size = const Size(360, 800), double textScale = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          accountSummaryProvider.overrideWith((ref) async => account),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(key: key, drawer: const AppMenuDrawer()),
        ),
      ),
    );
    key.currentState!.openDrawer();
    await tester.pumpAndSettle();
  }

  testWidgets('a student without an account is invited to sign up',
      (tester) async {
    await open(tester, null);
    expect(find.text('Sign up or sign in'), findsOneWidget);
    await tester.tap(find.text('Sign up or sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  testWidgets('the header says who is signed in and what is open',
      (tester) async {
    await open(tester, _account());
    expect(find.text('0911 223 344'), findsOneWidget);
    expect(find.text('Free papers'), findsOneWidget);
  });

  testWidgets('a paid account says every paper is unlocked', (tester) async {
    await open(tester, _account(paid: true));
    expect(find.text('Every paper unlocked'), findsOneWidget);
  });

  testWidgets('an expired sign-in asks to sign in again', (tester) async {
    await open(tester, _account(expired: true));
    expect(find.text('Sign in again'), findsOneWidget);
    expect(find.text('0911 223 344'), findsNothing);
  });

  testWidgets('Account comes first and the small print last', (tester) async {
    await open(tester, _account());
    double y(String text) => tester.getCenter(find.text(text)).dy;
    expect(y('0911 223 344'), lessThan(y('Settings')));
    expect(y('Settings'), lessThan(y('Privacy')));
    expect(y('Licences'), greaterThan(700));
  });

  testWidgets('every label starts on one edge', (tester) async {
    await open(tester, _account());
    double x(String text) => tester.getTopLeft(find.text(text)).dx;
    expect(x('Settings'), x('0911 223 344'));
    expect(x('Privacy'), x('0911 223 344'));
  });

  testWidgets('fits a phone on its side with large text', (tester) async {
    await open(tester, _account(), size: const Size(640, 320), textScale: 1.6);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Licences').hitTestable(), findsOneWidget);
  });
}
