// The app ↔ studio API contract (docs/production-hardening.md, API-1).
//
// test/fixtures/api_contract.json holds what the studio's real route
// handlers answer (recorded and kept current by
// content-studio/tests/api-contract.test.ts). This feeds those exact
// responses to the app's real parsers, and checks that the app sends the
// request bodies the studio was shown to accept.
import 'dart:convert';
import 'dart:io';

import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/features/account/data/account_api.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:flutter_test/flutter_test.dart';

final Map<String, dynamic> contract = jsonDecode(
  File('test/fixtures/api_contract.json').readAsStringSync(),
) as Map<String, dynamic>;

Map<String, dynamic> recorded(String name) =>
    contract[name] as Map<String, dynamic>;

/// Answers each request with one recorded response and remembers what the
/// app sent.
class ReplayClient implements NetworkClient {
  ReplayClient(this.responses);

  /// "METHOD /path" → recorded response name.
  final Map<String, String> responses;
  final sent = <String, Object?>{};
  final sentHeaders = <String, Map<String, String>>{};

  @override
  Future<HttpResult> send(String method, Uri uri,
      {Map<String, String> headers = const {}, Object? jsonBody}) async {
    final key = '$method ${uri.path}';
    final name = responses[key];
    if (name == null) fail('the app called $key, which this test does not expect');
    sent[key] = jsonBody;
    sentHeaders[key] = headers;
    final r = recorded(name);
    return HttpResult(r['status'] as int, jsonEncode(r['body']));
  }

  @override
  Future<String> getString(Uri uri) => throw UnimplementedError();

  @override
  Future<void> downloadToFile(Uri uri,
          {required File destination,
          void Function(int, int?)? onProgress,
          Map<String, String> headers = const {}}) =>
      throw UnimplementedError();
}

const orderPath = '/api/purchases/00000000-0000-4000-8000-00000000c0de';

AccountApi api(Map<String, String> responses, [ReplayClient? into]) =>
    AccountApi(network: into ?? ReplayClient(responses), baseUrl: 'https://studio.example');

void main() {
  final requests = contract['requests'] as Map<String, dynamic>;

  group('catalog', () {
    List<PublishedPaper> papers(String name) => [
          for (final p in (recorded(name)['body']['papers'] as List))
            PublishedPaper.fromJson(p as Map<String, dynamic>),
        ];

    test('open mode: every paper parses and is open', () {
      final list = papers('catalog_open');
      expect(list, hasLength(2));
      expect(list.map((p) => p.access), everyElement(PaperAccess.open));
      expect(list.first.downloadUrl, startsWith('https://'));
    });

    test('tiered mode: trial and paid are read as such', () {
      final list = papers('catalog_tiered');
      expect(list.map((p) => p.access), [PaperAccess.trial, PaperAccess.paid]);
      expect(list.map((p) => p.downloadUrl),
          everyElement(contains('/api/papers/')));
    });
  });

  group('sign-in', () {
    test('code, verify and refresh round-trip', () async {
      final client = ReplayClient({
        'POST /api/account/code': 'code',
        'POST /api/account/verify': 'verify',
        'POST /api/account/refresh': 'refresh',
      });
      final a = api(const {}, client);
      await a.requestCode('student@example.invalid', '0911223344');
      final session = await a.verifyCode('student@example.invalid', '0911223344', '123456');
      expect(session.accessToken, isNotEmpty);
      expect(session.userId, 'student-1');
      final refreshed = await a.refresh(session.refreshToken);
      expect(refreshed.accessToken, isNotEmpty);
      expect(client.sent['POST /api/account/code'], requests['code']);
      expect(client.sent['POST /api/account/verify'], requests['verify']);
      expect(client.sent['POST /api/account/refresh'], requests['refresh']);
    });

    test('a wrong code is reported as a wrong code', () async {
      final a = api({'POST /api/account/verify': 'verify_wrong_code'});
      await expectLater(
        a.verifyCode('student@example.invalid', '0911223344', '000000'),
        throwsA(isA<AccountApiException>()
            .having((e) => e.kind, 'kind', AccountErrorKind.invalidCode)),
      );
    });
  });

  group('purchase', () {
    test('product, order, submit, status and cancel parse', () async {
      final client = ReplayClient({
        'GET /api/purchases/product': 'product',
        'POST /api/purchases': 'create_purchase',
        'GET $orderPath': 'order',
        'POST $orderPath/submit': 'submit',
        'POST $orderPath/cancel': 'cancel',
      });
      final a = api(const {}, client);

      final offer = await a.product();
      expect(offer.available, isTrue);
      expect(offer.priceMinor, 50000);
      expect(offer.currency, 'ETB');
      expect(offer.paymentMethods.map((m) => m.id), ['telebirr'],
          reason: 'a method without account details must not be offered');

      final created = await a.createPurchase('token', requests['create_purchase']['idempotency_key'] as String);
      expect(created.status, 'awaiting_payment');
      expect(created.reference, startsWith('EUEE-'));
      expect(client.sent['POST /api/purchases'], requests['create_purchase']);
      expect(client.sentHeaders['POST /api/purchases']!['Authorization'], 'Bearer token');

      final order = await a.order('token', created.orderId);
      expect(order.amountMinor, 50000);

      final s = requests['submit'] as Map<String, dynamic>;
      final submitted = await a.submitPayment('token', created.orderId, PaymentReport(
        method: s['payment_method'] as String,
        transactionReference: s['transaction_reference'] as String,
        amountMinor: s['amount_minor'] as int,
        paidAt: DateTime.parse(s['paid_at'] as String),
        payerName: s['payer_name'] as String,
      ));
      expect(submitted.status, 'submitted');
      expect(submitted.transactionReference, 'CONTRACT123');
      expect(client.sent['POST $orderPath/submit'], s,
          reason: 'the app must send exactly the body the studio accepts');

      await a.cancel('token', created.orderId);
    });

    test('the refusals the app explains to students', () async {
      Future<void> expectKind(Future<Object?> call, AccountErrorKind kind) =>
          expectLater(call, throwsA(isA<AccountApiException>().having((e) => e.kind, 'kind', kind)));

      await expectKind(api({'POST /api/purchases': 'create_purchase_already_owned'}).createPurchase('t', 'k'),
          AccountErrorKind.alreadyOwned);
      final report = PaymentReport(method: 'telebirr', transactionReference: 'X1234', amountMinor: 1, paidAt: DateTime.utc(2027));
      final refused = api({'POST $orderPath/submit': 'submit_reference_in_use'});
      await expectKind(refused.submitPayment('t', orderPath.split('/').last, report), AccountErrorKind.conflict);
      await expectKind(api({'GET $orderPath': 'order_signed_out'}).order('t', orderPath.split('/').last),
          AccountErrorKind.sessionExpired);
    });
  });

  group('entitlements', () {
    test('none, then active', () async {
      expect(await api({'GET /api/me/entitlements': 'entitlements_none'}).entitlements('t'), isEmpty);
      final active = await api({'GET /api/me/entitlements': 'entitlements_active'}).entitlements('t');
      expect(active.single.productId, 'all_papers_lifetime');
      expect(active.single.status, 'active');
    });
  });
}
