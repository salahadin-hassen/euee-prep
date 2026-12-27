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
import 'package:euee_prep/features/settings/presentation/common_questions_screen.dart';

AccountSummary _account({String? name = 'Abebe Kebede'}) => AccountSummary(
      userId: 'u',
      phone: '+251911223344',
      name: name,
      hasLifetimeAccess: false,
      needsSignIn: false,
    );

const _allLinks = AppMenuDrawer(
  supportTelegram: 'support',
  channelTelegram: 'channel',
  shareLink: 'https://example.invalid/app',
);

void main() {
  late db.AppDatabase database;
  setUp(() => database = db.AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  Future<void> open(
    WidgetTester tester,
    AccountSummary? account, {
    AppMenuDrawer drawer = _allLinks,
    Size size = const Size(360, 800),
    double textScale = 1,
  }) async {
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
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(key: key, drawer: drawer),
        ),
      ),
    );
    key.currentState!.openDrawer();
    await tester.pumpAndSettle();
  }

  testWidgets('shows who is signed in', (tester) async {
    await open(tester, _account());
    expect(find.text('Abebe Kebede'), findsOneWidget);
    expect(find.text('0911 223 344'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Not signed in'), findsNothing);
  });

  testWidgets('an account without a known name shows its number',
      (tester) async {
    await open(tester, _account(name: null));
    expect(find.text('0911 223 344'), findsOneWidget);
  });

  testWidgets('signed out, the first row leads to signing up', (tester) async {
    await open(tester, null);
    expect(find.text('Not signed in'), findsOneWidget);
    await tester.tap(find.text('Sign up or sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  testWidgets('a row with nowhere to go is left out', (tester) async {
    await open(tester, _account(),
        drawer: const AppMenuDrawer(
            supportTelegram: '', channelTelegram: 'channel', shareLink: ''));
    expect(find.text('Communicate'), findsOneWidget);
    expect(find.text('Join us on Telegram'), findsOneWidget);
    expect(find.text('Contact support'), findsNothing);
    expect(find.text('Share the app'), findsNothing);
  });

  testWidgets('without any link the whole section is left out', (tester) async {
    await open(tester, _account(),
        drawer: const AppMenuDrawer(
            supportTelegram: '', channelTelegram: '', shareLink: ''));
    expect(find.text('Communicate'), findsNothing);
    expect(find.text('Privacy'), findsOneWidget);
  });

  testWidgets('says so when Telegram cannot be opened', (tester) async {
    await open(tester, _account());
    await tester.tap(find.text('Contact support'));
    await tester.pumpAndSettle();
    expect(find.textContaining('@support'), findsOneWidget);
  });

  testWidgets('a question opens to its answer', (tester) async {
    await open(tester, _account());
    await tester.tap(find.text('Common questions'));
    await tester.pumpAndSettle();
    expect(find.byType(CommonQuestionsScreen), findsOneWidget);
    expect(find.textContaining('new password'), findsNothing);
    await tester.tap(find.text('I forgot my password'));
    await tester.pumpAndSettle();
    expect(find.textContaining('new password'), findsOneWidget);
  });

  testWidgets('scrolls on a phone on its side with large text', (tester) async {
    await open(tester, _account(), size: const Size(640, 320), textScale: 1.6);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Share the app'), 100,
        scrollable: find.descendant(
            of: find.byType(Drawer), matching: find.byType(Scrollable)));
    expect(tester.takeException(), isNull);
  });
}
