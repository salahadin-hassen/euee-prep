import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/data/account_api.dart';
import 'package:euee_prep/features/account/domain/account_repository.dart';
import 'package:euee_prep/features/account/domain/phone.dart';
import 'package:euee_prep/features/account/domain/purchase_service.dart';
import 'package:euee_prep/features/account/presentation/account_messages.dart';
import 'package:euee_prep/features/account/presentation/sign_in_form.dart';
import 'package:euee_prep/features/account/presentation/unlock_screen.dart';

/// The manual-transfer unlock screen (Decision 047). The server is faked; the
/// rules it enforces are tested in content-studio (handlers) and
/// supabase/tests/access.sql (database).

const _telebirr = PaymentMethod(
  id: 'telebirr',
  displayName: 'Telebirr',
  accountName: 'Test Account',
  accountNumber: '0000000000',
);

PurchaseOrder _order(String status, {String? reason}) => PurchaseOrder(
      orderId: '00000000-0000-4000-8000-000000000001',
      reference: 'EUEE-TEST2345',
      status: status,
      amountMinor: 1000,
      currency: 'TST',
      transactionReference: status == 'awaiting_payment' ? null : 'ABC12345',
      declaredAmountMinor: status == 'awaiting_payment' ? null : 1000,
      rejectionReason: reason,
    );

class _FakePurchases implements PurchaseService {
  String? pending;
  PurchaseOrder? next;
  final reports = <PaymentReport>[];
  int starts = 0;

  @override
  Future<ProductOffer> offer() async => throw UnimplementedError();

  @override
  Future<String?> pendingOrderId() async => pending;

  @override
  Future<PurchaseOrder> start() async {
    starts++;
    final o = _order('awaiting_payment');
    pending = o.orderId;
    return o;
  }

  @override
  Future<PurchaseOrder> refresh(String orderId) async => next!;

  @override
  Future<PurchaseOrder> submit(String orderId, PaymentReport report) async {
    reports.add(report);
    return _order('submitted');
  }

  @override
  Future<void> cancel(String orderId) async => pending = null;
}

class _OfflineNetwork implements NetworkClient {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw NetworkRequestException(Uri.parse('x'));
}

void main() {
  late AppDatabase database;
  late _FakePurchases purchases;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    purchases = _FakePurchases();
  });
  tearDown(() => database.close());

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget screen({
    bool signedIn = true,
    bool owns = false,
    ProductOffer? offer,
  }) =>
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          networkClientProvider.overrideWithValue(_OfflineNetwork()),
          purchaseServiceProvider.overrideWithValue(purchases),
          productOfferProvider.overrideWith((ref) async =>
              offer ??
              const ProductOffer(
                productId: 'all_papers_lifetime',
                title: 'All papers',
                available: true,
                priceMinor: 1000,
                currency: 'TST',
                paymentMethods: [_telebirr],
              )),
          accountSummaryProvider.overrideWith((ref) async => signedIn
              ? const AccountSummary(
                  userId: 'user-a',
                  email: 'a@x.test',
                  hasLifetimeAccess: false,
                  needsSignIn: false)
              : null),
          lifetimeAccessProvider.overrideWith((ref) async => owns),
        ],
        child: MaterialApp(
          home: UnlockScreen(now: () => DateTime(2026, 12, 22, 10)),
        ),
      );

  testWidgets('signed out: asks for phone and email before anything else',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(screen(signedIn: false));
    await tester.pumpAndSettle();
    expect(find.byType(SignInForm), findsOneWidget);
    expect(find.byKey(const Key('account-phone')), findsOneWidget);
    expect(find.byKey(const Key('unlock-start')), findsNothing);
  });

  testWidgets('signing in without a valid phone number sends nothing',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(screen(signedIn: false));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('account-email')), 'a@x.test');
    await tester.tap(find.text('Email me a code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your phone number, for example 0911 223344.'),
        findsOneWidget);
    expect(find.byKey(const Key('account-code')), findsNothing);
  });

  testWidgets('without a price or an account there is nothing to press, and no excuse',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(screen(
        offer: const ProductOffer(
            productId: 'all_papers_lifetime', title: 't', available: false)));
    await tester.pumpAndSettle();
    expect(find.textContaining('not open'), findsNothing);
    expect(find.textContaining('not set'), findsNothing);
    expect(find.byKey(const Key('unlock-start')), findsNothing);
    expect(find.text('I already paid: check my access'), findsOneWidget);
  });

  testWidgets(
      'shows the server\'s reference, amount and account, and the PIN warning',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock-start')));
    await tester.pumpAndSettle();

    expect(find.text('EUEE-TEST2345'), findsOneWidget);
    expect(find.text('10.00 TST'), findsWidgets);
    expect(find.text('0000000000'), findsOneWidget);
    expect(find.text('Keep your PIN to yourself'), findsOneWidget);
    expect(find.textContaining('PIN'), findsWidgets);
    // No field anywhere asks for a PIN, password or code.
    for (final f in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(f.decoration?.labelText ?? '', isNot(matches(RegExp('PIN|password|OTP|code', caseSensitive: false))));
    }
  });

  testWidgets('validates the report, then shows it as being checked, and unlocks nothing',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock-start')));
    await tester.pumpAndSettle();

    final submit = find.byKey(const Key('unlock-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unlock-form-error')), findsOneWidget);
    expect(purchases.reports, isEmpty);

    await tester.enterText(find.byKey(const Key('unlock-reference')), 'abc 12345');
    await tester.enterText(find.byKey(const Key('unlock-amount')), '10');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(purchases.reports, hasLength(1));
    final r = purchases.reports.single;
    expect(r.method, 'telebirr', reason: 'the only method is preselected');
    expect(r.transactionReference, 'ABC12345');
    expect(r.amountMinor, 1000);
    expect(find.text('We are checking your payment'), findsOneWidget);
    expect(find.text('Every paper and note is unlocked'), findsNothing);
  });

  testWidgets('a CBE receipt link is sent as pasted, capitals and all',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(screen(
        offer: const ProductOffer(
      productId: 'all_papers_lifetime',
      title: 'All papers',
      available: true,
      priceMinor: 1000,
      currency: 'TST',
      paymentMethods: [
        PaymentMethod(
            id: 'cbe',
            displayName: 'CBE',
            accountName: 'Test Account',
            accountNumber: '0000000000000'),
      ],
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock-start')));
    await tester.pumpAndSettle();
    const link = 'https://mbreciept.cbe.com.et/v2-aBcDeFgHiJkLmNoP';
    await tester.enterText(find.byKey(const Key('unlock-reference')), link);
    await tester.enterText(find.byKey(const Key('unlock-amount')), '10');
    final submit = find.byKey(const Key('unlock-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(purchases.reports.single.transactionReference, link);
  });

  testWidgets('cancelling an order asks first', (tester) async {
    tall(tester);
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock-start')));
    await tester.pumpAndSettle();

    final cancel = find.text('Cancel this order');
    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep order'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unlock-submit')), findsOneWidget);

    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unlock-submit')), findsNothing);
    expect(find.textContaining('Order cancelled'), findsOneWidget);
  });

  testWidgets('a rejected order shows the reason and offers a new order',
      (tester) async {
    tall(tester);
    purchases.pending = '00000000-0000-4000-8000-000000000001';
    purchases.next = _order('rejected', reason: 'No transfer with that reference.');
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('No transfer with that reference.'), findsOneWidget);
    expect(find.text('Buy lifetime access'), findsOneWidget);
  });

  testWidgets('an approved order alone does not show the unlock',
      (tester) async {
    tall(tester);
    purchases.pending = '00000000-0000-4000-8000-000000000001';
    purchases.next = _order('approved');
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('Every paper and note is unlocked'), findsNothing);
  });

  testWidgets('the server\'s entitlement shows the unlock', (tester) async {
    tall(tester);
    await tester.pumpWidget(screen(owns: true));
    await tester.pumpAndSettle();
    expect(find.text('Every paper and note is unlocked'), findsOneWidget);
  });

  test('phone numbers follow the server rule', () {
    expect(normalisePhone('0911 223344'), '+251911223344');
    expect(normalisePhone('+251 711-223344'), '+251711223344');
    expect(normalisePhone('911223344'), '+251911223344');
    for (final bad in ['', '12345', '0811223344', '09112233445', '+1 555 123 4567']) {
      expect(normalisePhone(bad), isNull, reason: bad);
    }
  });

  test('amounts are read like the studio reads them', () {
    expect(parseMajorAmount('350'), 35000);
    expect(parseMajorAmount('350.5'), 35050);
    expect(parseMajorAmount('1,250.00'), 125000);
    for (final bad in ['', '0', '-5', '3.141', 'abc']) {
      expect(parseMajorAmount(bad), isNull, reason: bad);
    }
  });
}
