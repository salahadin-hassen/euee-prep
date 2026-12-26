import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/security/content_cipher.dart';
import 'package:euee_prep/core/security/content_protection.dart';
import 'package:euee_prep/features/account/data/account_api.dart';
import 'package:euee_prep/features/account/data/account_local_store.dart';
import 'package:euee_prep/features/account/domain/account_repository.dart';
import 'package:euee_prep/features/account/domain/purchase_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../exams/support/fakes.dart';

/// A tiny stand-in for the studio's account and purchase endpoints.
class FakeServer {
  FakeServer(this.network) {
    network.routes['POST /api/account/code'] =
        (_, __) => const HttpResult(202, '{"sent":true}');
    network.routes['POST /api/account/verify'] = (_, body) {
      final b = body as Map;
      phones.add(b['phone'] as String?);
      if (b['phone'] == null) return const HttpResult(400, '{}');
      if (b['code'] != '123456') return const HttpResult(401, '{}');
      return _session(users[b['email']]!);
    };
    network.routes['POST /api/account/refresh'] = (_, body) {
      final t = (body as Map)['refresh_token'] as String;
      refreshCalls.add(t);
      final user = refreshTokens.remove(t);
      if (user == null) return const HttpResult(401, '{}');
      return _session(user);
    };
    network.routes['GET /api/me/entitlements'] = (headers, _) {
      final user = _bearer(headers);
      if (user == null) return const HttpResult(401, '{}');
      if (offline) throw NetworkRequestException(Uri.parse('x'));
      return HttpResult(200, jsonEncode({
        'entitlements': [
          if (owners.contains(user))
            {
              'product_id': 'all_papers_lifetime',
              'status': 'active',
              'granted_at': '2026-12-22T00:00:00Z',
              'revoked_at': null,
            },
        ],
      }));
    };
    network.routes['POST /api/purchases'] = (headers, body) {
      final user = _bearer(headers);
      if (user == null) return const HttpResult(401, '{}');
      final key = (body as Map)['idempotency_key'] as String;
      keys.add(key);
      final id = orders.putIfAbsent('$user|$key',
          () => '00000000-0000-4000-8000-00000000000${orders.length + 1}');
      routeOrder(id);
      return HttpResult(201, jsonEncode(_order(id)));
    };
  }

  Map<String, Object?> _order(String id) => {
        'order_id': id,
        'reference': 'EUEE-TEST${id.substring(id.length - 4)}',
        'status': orderStatus[id] ?? 'awaiting_payment',
        'amount_minor': 1000,
        'currency': 'TST',
        'rejection_reason': rejection[id],
        'transaction_reference': submitted[id]?['transaction_reference'],
      };

  void routeOrder(String id) {
    network.routes['GET /api/purchases/$id'] = (headers, _) => _bearer(headers) == null
        ? const HttpResult(401, '{}')
        : HttpResult(200, jsonEncode(_order(id)));
    network.routes['POST /api/purchases/$id/submit'] = (headers, body) {
      if (_bearer(headers) == null) return const HttpResult(401, '{}');
      if ((orderStatus[id] ?? 'awaiting_payment') != 'awaiting_payment') {
        return const HttpResult(409, '{"error":"This order has already been reported or closed.","reason":"invalid_state"}');
      }
      submitted[id] = Map<String, Object?>.from(body as Map);
      orderStatus[id] = 'submitted';
      return HttpResult(200, jsonEncode(_order(id)));
    };
    network.routes['POST /api/purchases/$id/cancel'] = (headers, _) {
      if (_bearer(headers) == null) return const HttpResult(401, '{}');
      if ((orderStatus[id] ?? 'awaiting_payment') != 'awaiting_payment') {
        return const HttpResult(409, '{"reason":"invalid_state"}');
      }
      orderStatus[id] = 'cancelled';
      return HttpResult(200, jsonEncode({'order_id': id, 'status': 'cancelled'}));
    };
  }

  final FakeNetworkClient network;
  final users = {'a@x.test': 'user-a', 'b@x.test': 'user-b'};
  final owners = <String>{};
  final accessTokens = <String, String>{};
  final refreshTokens = <String, String>{};
  final refreshCalls = <String>[];
  final keys = <String>[];
  final orders = <String, String>{};
  final orderStatus = <String, String>{};
  final rejection = <String, String>{};
  final submitted = <String, Map<String, Object?>>{};
  final phones = <String?>[];
  bool offline = false;
  int _n = 0;

  String? _bearer(Map<String, String> headers) {
    final h = headers['Authorization'];
    return h == null ? null : accessTokens[h.substring(7)];
  }

  HttpResult _session(String user) {
    _n++;
    accessTokens['at$_n'] = user;
    refreshTokens['rt-$user-$_n'] = user;
    return HttpResult(200, jsonEncode({
      'access_token': 'at$_n',
      'refresh_token': 'rt-$user-$_n',
      'expires_in': 3600,
      'user': {'id': user, 'email': users.entries.firstWhere((e) => e.value == user).key},
    }));
  }
}

void main() {
  late AppDatabase db;
  late FakeNetworkClient network;
  late FakeServer server;
  late FakeKeyWrapper wrapper;
  late DateTime now;

  AccountRepository repo() => AccountRepository(
        api: AccountApi(network: network, baseUrl: 'https://studio.test'),
        store: AccountLocalStore(db,
            protection: ContentProtection(db, wrapper)),
        now: () => now,
      );

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    network = FakeNetworkClient();
    server = FakeServer(network);
    wrapper = FakeKeyWrapper();
    now = DateTime.utc(2026, 12, 22, 10);
  });
  tearDown(() => db.close());

  group('without an account', () {
    test('nothing is unlocked and nothing is asked of the server', () async {
      final r = repo();
      expect(await r.current(), isNull);
      expect(await r.hasLifetimeAccess(), isFalse);
      expect(await r.accessToken(), isNull);
      expect(network.sent, isEmpty);
    });
  });

  group('sign-in and restore', () {
    test('restores a purchase made on another phone', () async {
      server.owners.add('user-a');
      final summary = await repo().signIn('a@x.test', '+251911223344', '123456');
      expect(summary.hasLifetimeAccess, isTrue);
      expect(await repo().hasLifetimeAccess(), isTrue,
          reason: 'a fresh repository (app restart) reads the cache');
    });

    test('sends the phone number with the code, for the record only', () async {
      await repo().signIn('a@x.test', '+251911223344', '123456');
      expect(server.phones, ['+251911223344']);
      expect(network.sent.where((r) => r.contains('sms')), isEmpty);
    });

    test('a wrong code signs nobody in', () async {
      await expectLater(repo().signIn('a@x.test', '+251911223344', '000000'),
          throwsA(isA<AccountApiException>().having(
              (e) => e.kind, 'kind', AccountErrorKind.invalidCode)));
      expect(await repo().current(), isNull);
    });

    test('signing in without a purchase unlocks nothing', () async {
      final summary = await repo().signIn('b@x.test', '+251911223344', '123456');
      expect(summary.hasLifetimeAccess, isFalse);
    });

    test('the refresh token is stored sealed, never the access token',
        () async {
      await repo().signIn('a@x.test', '+251911223344', '123456');
      final row = await db.select(db.accountSessions).getSingle();
      expect(ContentCipher.isSealed(row.refreshToken), isTrue);
      expect(row.refreshToken, isNot(contains('rt-')));
      final all = (await db.customSelect('SELECT * FROM account_sessions').get())
          .map((r) => r.data.values.join('|'))
          .join();
      expect(all, isNot(contains('at1')));
    });
  });

  group('offline', () {
    test('access confirmed once keeps working with no connection', () async {
      server.owners.add('user-a');
      await repo().signIn('a@x.test', '+251911223344', '123456');
      network.routes.clear();
      expect(await repo().hasLifetimeAccess(), isTrue);
    });

    test('a failed sync leaves the cached access as it was', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn('a@x.test', '+251911223344', '123456');
      server.offline = true;
      await expectLater(r.syncEntitlements(), throwsA(isA<AccountApiException>()));
      expect(await r.hasLifetimeAccess(), isTrue);
    });
  });

  group('while a request is under way', () {
    // Answers arrive through [gate], after something else has happened.
    late Completer<void> gate;
    void hold(String route) {
      gate = Completer<void>();
      network.gates[route] = gate.future;
    }

    test('signing out during a refresh stays signed out', () async {
      server.owners.add('user-a');
      await repo().signIn('a@x.test', '+251911223344', '123456');
      hold('POST /api/account/refresh');
      final r = repo();
      final sync = expectLater(
          r.syncEntitlements(), throwsA(isA<AccountApiException>()));
      await pumpEventQueue();
      await r.signOut();
      gate.complete();
      await sync;
      expect(await r.current(), isNull);
      expect(await r.hasLifetimeAccess(), isFalse);
      expect(await db.select(db.accountEntitlements).get(), isEmpty);
    });

    test('signing out while access is read back stays locked', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn('a@x.test', '+251911223344', '123456');
      hold('GET /api/me/entitlements');
      final sync = r.syncEntitlements();
      await pumpEventQueue();
      await r.signOut();
      gate.complete();
      expect(await sync, isFalse);
      expect(await db.select(db.accountEntitlements).get(), isEmpty);
    });

    test("a late refresh never replaces the account signed in since",
        () async {
      await repo().signIn('a@x.test', '+251911223344', '123456');
      hold('POST /api/account/refresh');
      final r = repo();
      final late = r.accessToken();
      await pumpEventQueue();
      await r.signIn('b@x.test', '+251911223344', '123456');
      gate.complete();
      expect(await late, isNull);
      expect((await r.current())!.userId, 'user-b');
      expect((await repo().current())!.userId, 'user-b');
    });
  });

  group('after a restart', () {
    Matcher fails(AccountErrorKind kind) => throwsA(
        isA<AccountApiException>().having((e) => e.kind, 'kind', kind));

    test('offline, throttled or a server fault is not a lost session',
        () async {
      await repo().signIn('b@x.test', '+251911223344', '123456');
      for (final (answer, kind) in [
        (null, AccountErrorKind.network),
        (429, AccountErrorKind.tooManyAttempts),
        (502, AccountErrorKind.server),
        (503, AccountErrorKind.server),
      ]) {
        network.routes['POST /api/account/refresh'] = (_, __) => answer == null
            ? throw NetworkRequestException(Uri.parse('x'))
            : HttpResult(answer, '{}');
        final r = repo();
        await expectLater(r.syncEntitlements(), fails(kind));
        expect((await r.current())!.needsSignIn, isFalse);
        expect(await r.accessToken(), isNull, reason: 'free papers go on');
      }
    });

    test('screens hear about every change without asking', () async {
      var changes = 0;
      final r = AccountRepository(
        api: AccountApi(network: network, baseUrl: 'https://studio.test'),
        store: AccountLocalStore(db),
        now: () => now,
        onChanged: () => changes++,
      );
      await r.signIn('a@x.test', '+251911223344', '123456');
      expect(changes, 2, reason: 'the session, then its access');
      await r.syncEntitlements();
      expect(changes, 3);
      await r.signOut();
      expect(changes, 4);
    });
  });

  group('account changes', () {
    test("switching accounts never carries the first account's access over",
        () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn('a@x.test', '+251911223344', '123456');
      expect(await r.hasLifetimeAccess(), isTrue);

      final b = await r.signIn('b@x.test', '+251911223344', '123456');
      expect(b.userId, 'user-b');
      expect(b.hasLifetimeAccess, isFalse);
      expect(await db.select(db.accountEntitlements).get(), isEmpty);
    });

    test('a refund or revocation is picked up on the next sync', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn('a@x.test', '+251911223344', '123456');
      server.owners.clear();
      expect(await r.syncEntitlements(), isFalse);
      expect(await r.hasLifetimeAccess(), isFalse);
    });

    test('signing out locks paid papers and forgets the session', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn('a@x.test', '+251911223344', '123456');
      await r.signOut();
      expect(await r.current(), isNull);
      expect(await r.hasLifetimeAccess(), isFalse);
      expect(await r.accessToken(), isNull);
    });
  });

  group('tokens', () {
    test('an expired access token is refreshed once and the refresh token rotates',
        () async {
      final r = repo();
      await r.signIn('a@x.test', '+251911223344', '123456');
      final first = await r.accessToken();
      expect(server.refreshCalls, isEmpty);

      now = now.add(const Duration(hours: 2));
      final results = await Future.wait([r.accessToken(), r.accessToken()]);
      expect(results.toSet(), hasLength(1), reason: 'one refresh, shared');
      expect(results.first, isNot(first));
      expect(server.refreshCalls, hasLength(1));

      // The old refresh token is spent; the new one is what is stored.
      final stored = await AccountLocalStore(db,
              protection: ContentProtection(db, wrapper))
          .session();
      expect(stored!.refreshToken, isNot(server.refreshCalls.single));
    });

    test('after a restart the stored refresh token gets a new access token',
        () async {
      await repo().signIn('a@x.test', '+251911223344', '123456');
      final token = await repo().accessToken();
      expect(token, isNotNull);
      expect(server.refreshCalls, hasLength(1));
    });

    test('a rejected refresh asks for sign-in but keeps confirmed access',
        () async {
      server.owners.add('user-a');
      await repo().signIn('a@x.test', '+251911223344', '123456');
      server.refreshTokens.clear();
      final r = repo();
      expect(await r.accessToken(), isNull);
      final summary = await r.current();
      expect(summary!.needsSignIn, isTrue);
      expect(summary.hasLifetimeAccess, isTrue);
    });

    test('restored onto another phone: the session cannot be read, sign in again',
        () async {
      server.owners.add('user-a');
      await repo().signIn('a@x.test', '+251911223344', '123456');
      wrapper.lost = true;
      final summary = await repo().current();
      expect(summary!.needsSignIn, isTrue);
      expect(await repo().accessToken(), isNull);
    });
  });

  group('purchase', () {
    PurchaseService purchases(AccountRepository r) =>
        PurchaseService(
          api: AccountApi(network: network, baseUrl: 'https://studio.test'),
          account: r,
          db: db,
        );

    test('needs a signed-in account', () async {
      await expectLater(purchases(repo()).start(),
          throwsA(isA<AccountApiException>()));
      expect(server.keys, isEmpty);
    });

    test('an order and its key stay with the account that made them', () async {
      final r = repo();
      final p = purchases(r);
      await r.signIn('a@x.test', '+251911223344', '123456');
      final a = await p.start();
      await r.signOut();
      await r.signIn('b@x.test', '+251911223344', '123456');
      expect(await p.pendingOrderId(), isNull);
      await p.start();
      expect(server.keys.toSet(), hasLength(2));
      await r.signIn('a@x.test', '+251911223344', '123456');
      expect(await p.pendingOrderId(), a.orderId);
    });

    test('a key whose order was finished elsewhere is replaced', () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      await p.start();
      final used = server.keys.single;
      final create = network.routes['POST /api/purchases']!;
      network.routes['POST /api/purchases'] = (headers, body) =>
          (body as Map)['idempotency_key'] == used
              ? const HttpResult(409, '{"reason":"idempotency_conflict"}')
              : create(headers, body);
      final order = await p.start();
      expect(order.stage, PurchaseStage.awaitingPayment);
      expect(server.keys.last, isNot(used));
      expect(await p.pendingOrderId(), order.orderId);
    });

    test('an order the server does not know is forgotten', () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      network.routes.remove('GET /api/purchases/${order.orderId}');
      await expectLater(
          p.refresh(order.orderId), throwsA(isA<AccountApiException>()));
      expect(await p.pendingOrderId(), isNull);
    });

    test('tapping twice reuses one idempotency key and one order', () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final a = await p.start();
      final b = await p.start();
      expect(server.keys.toSet(), hasLength(1));
      expect(a.orderId, b.orderId);
      expect(await p.pendingOrderId(), a.orderId);
    });

    PaymentReport report() => PaymentReport(
          method: 'telebirr',
          transactionReference: 'ABC12345',
          amountMinor: 1000,
          paidAt: DateTime.utc(2026, 12, 22, 9),
          payerName: 'Abebe',
        );

    test('a new order waits for payment and grants nothing', () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final order = await purchases(r).start();
      expect(order.stage, PurchaseStage.awaitingPayment);
      expect(order.reference, startsWith('EUEE-'));
      expect(await r.hasLifetimeAccess(), isFalse);
    });

    test('reporting a transfer sends only the report fields, and grants nothing',
        () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      final after = await p.submit(order.orderId, report());
      expect(after.stage, PurchaseStage.submitted);
      expect(server.submitted[order.orderId]!.keys.toSet(), {
        'payment_method', 'transaction_reference', 'amount_minor', 'paid_at', 'payer_name',
      });
      expect(await r.hasLifetimeAccess(), isFalse);
      expect(await p.pendingOrderId(), order.orderId,
          reason: 'still open: the app keeps following it');
    });

    test('approved: access is read back from the server and the order is forgotten',
        () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      await p.submit(order.orderId, report());
      server.orderStatus[order.orderId] = 'approved';
      server.owners.add('user-b');

      expect((await p.refresh(order.orderId)).stage, PurchaseStage.approved);
      expect(await r.hasLifetimeAccess(), isTrue);
      expect(await p.pendingOrderId(), isNull);
    });

    test('an approved order the server has not granted unlocks nothing',
        () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      server.orderStatus[order.orderId] = 'approved';

      await p.refresh(order.orderId);
      expect(await r.hasLifetimeAccess(), isFalse,
          reason: 'only the entitlement list grants access');
    });

    test('rejected: the reason reaches the student, nothing unlocks, and the next attempt is a new order',
        () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      await p.submit(order.orderId, report());
      server.orderStatus[order.orderId] = 'rejected';
      server.rejection[order.orderId] = 'No transfer with that reference.';

      final after = await p.refresh(order.orderId);
      expect(after.stage, PurchaseStage.rejected);
      expect(after.rejectionReason, 'No transfer with that reference.');
      expect(await r.hasLifetimeAccess(), isFalse);
      await p.start();
      expect(server.keys.toSet(), hasLength(2));
    });

    test('a second report of the same order is refused with the server message',
        () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      await p.submit(order.orderId, report());
      await expectLater(
        p.submit(order.orderId, report()),
        throwsA(isA<AccountApiException>()
            .having((e) => e.kind, 'kind', AccountErrorKind.conflict)),
      );
    });

    test('cancelling forgets the order', () async {
      final r = repo();
      await r.signIn('b@x.test', '+251911223344', '123456');
      final p = purchases(r);
      final order = await p.start();
      await p.cancel(order.orderId);
      expect(await p.pendingOrderId(), isNull);
      expect(server.orderStatus[order.orderId], 'cancelled');
    });
  });
}
