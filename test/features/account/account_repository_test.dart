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
    network.routes['POST /api/account/signup'] = (_, body) {
      final b = body as Map;
      if (users.containsKey(b['phone'])) {
        return const HttpResult(409, '{"reason":"number_taken"}');
      }
      return _session(users[b['phone'] as String] = 'user-new');
    };
    network.routes['POST /api/account/signin'] = (_, body) {
      final b = body as Map;
      if (b['password'] != 'secret-1') return const HttpResult(401, '{}');
      if (movedAway) return elsewhere;
      return _session(users[b['phone']]!);
    };
    network.routes['POST /api/account/refresh'] = (_, body) {
      final t = (body as Map)['refresh_token'] as String;
      refreshCalls.add(t);
      if (movedAway) return elsewhere;
      final user = refreshTokens.remove(t);
      if (user == null) return const HttpResult(401, '{}');
      return _session(user);
    };
    network.routes['POST /api/account/return'] = (_, __) {
      if (returnDown) throw NetworkRequestException(Uri.parse('x'));
      final user = holder;
      if (user == null || movedAway) {
        return const HttpResult(404, '{"reason":"no_account"}');
      }
      return _session(user, phone: '+251911000001');
    };
    network.routes['POST /api/account/signout'] = (_, __) {
      if (returnDown) throw NetworkRequestException(Uri.parse('x'));
      holder = null;
      return const HttpResult(200, '{"signed_out":true}');
    };
    network.routes['GET /api/me/entitlements'] = (headers, _) {
      final user = _bearer(headers);
      if (user == null) return const HttpResult(401, '{}');
      if (offline) throw NetworkRequestException(Uri.parse('x'));
      if (movedAway) return elsewhere;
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
  final users = {'+251911000001': 'user-a', '+251911000002': 'user-b'};
  final names = <String, String>{};
  final owners = <String>{};
  final accessTokens = <String, String>{};
  final refreshTokens = <String, String>{};
  final refreshCalls = <String>[];
  final keys = <String>[];
  final orders = <String, String>{};
  final orderStatus = <String, String>{};
  final rejection = <String, String>{};
  final submitted = <String, Map<String, Object?>>{};

  /// The account this phone is signed back in to (Decision 068).
  String? holder;
  bool returnDown = false;

  /// Support moved the account to another phone.
  bool movedAway = false;
  static const elsewhere = HttpResult(403, '{"reason":"other_phone"}');
  bool offline = false;
  int _n = 0;

  String? _bearer(Map<String, String> headers) {
    final h = headers['Authorization'];
    return h == null ? null : accessTokens[h.substring(7)];
  }

  HttpResult _session(String user, {String? phone}) {
    _n++;
    accessTokens['at$_n'] = user;
    refreshTokens['rt-$user-$_n'] = user;
    return HttpResult(200, jsonEncode({
      'access_token': 'at$_n',
      'refresh_token': 'rt-$user-$_n',
      'expires_in': 3600,
      'user': {
        'id': user,
        if (names[user] != null) 'name': names[user],
        if (phone != null) 'phone': phone,
      },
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
    test('restores a purchase after a reinstall', () async {
      server.owners.add('user-a');
      final summary = await repo().signIn(phone: '+251911000001', password: 'secret-1');
      expect(summary.hasLifetimeAccess, isTrue);
      expect(await repo().hasLifetimeAccess(), isTrue,
          reason: 'a fresh repository (app restart) reads the cache');
    });

    test('signs up, and a number in use is reported as such', () async {
      final made = await repo().signUp(
          name: 'Abebe', phone: '+251911000003', password: 'secret-1');
      expect(made.phone, '+251911000003');
      expect(made.hasLifetimeAccess, isFalse);
      await expectLater(
          repo().signUp(
              name: 'Abebe', phone: '+251911000001', password: 'secret-1'),
          throwsA(isA<AccountApiException>().having(
              (e) => e.kind, 'kind', AccountErrorKind.numberTaken)));
    });

    test('the number shown survives a refresh', () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      final later = repo();
      await later.requireToken();
      expect((await later.current())!.phone, '+251911000001');
    });

    test('the name comes from the server, and leaves with the account',
        () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      expect((await repo().current())!.name, isNull,
          reason: 'signed in before the server sent names');
      server.names['user-a'] = 'Abebe';
      final r = repo();
      await r.requireToken();
      expect((await r.current())!.name, 'Abebe');
      await repo().signIn(phone: '+251911000002', password: 'secret-1');
      expect((await repo().current())!.name, isNull,
          reason: 'never the last student\'s name');
      await repo().signOut();
      expect(await db.getSetting('account_name'), isNull);
    });

    test('an unlocked account on another phone signs nobody in here', () async {
      server.movedAway = true;
      await expectLater(
          repo().signIn(phone: '+251911000001', password: 'secret-1'),
          throwsA(isA<AccountApiException>()
              .having((e) => e.kind, 'kind', AccountErrorKind.otherPhone)));
      expect(await repo().current(), isNull);
    });

    test('once moved away, this phone forgets the account and its access',
        () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      expect(await r.hasLifetimeAccess(), isTrue);
      server.movedAway = true;
      for (final asked in [r, repo()]) {
        // With a token still in hand, then after a restart that has to refresh.
        await expectLater(
            asked.syncEntitlements().then((has) {
              if (!has) throw const AccountApiException(AccountErrorKind.otherPhone);
            }),
            throwsA(isA<AccountApiException>()));
        expect(await asked.hasLifetimeAccess(), isFalse);
        expect(await asked.current(), isNull);
      }
    });

    test('a refresh refused for another phone locks it too; offline does not',
        () async {
      server.owners.add('user-a');
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server.offline = true;
      final r = repo();
      await expectLater(r.syncEntitlements(), throwsA(anything));
      expect(await r.hasLifetimeAccess(), isTrue);
      server
        ..offline = false
        ..movedAway = true;
      expect(await repo().accessToken(), isNull);
      expect(await repo().hasLifetimeAccess(), isFalse);
    });

    test('a wrong password signs nobody in', () async {
      await expectLater(repo().signIn(phone: '+251911000001', password: 'wrong-one'),
          throwsA(isA<AccountApiException>().having(
              (e) => e.kind, 'kind', AccountErrorKind.wrongPassword)));
      expect(await repo().current(), isNull);
    });

    test('signing in without a purchase unlocks nothing', () async {
      final summary = await repo().signIn(phone: '+251911000002', password: 'secret-1');
      expect(summary.hasLifetimeAccess, isFalse);
    });

    test('the refresh token is stored sealed, never the access token',
        () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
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
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      network.routes.clear();
      expect(await repo().hasLifetimeAccess(), isTrue);
    });

    test('a failed sync leaves the cached access as it was', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      server.offline = true;
      await expectLater(r.syncEntitlements(), throwsA(isA<AccountApiException>()));
      expect(await r.hasLifetimeAccess(), isTrue);
    });
  });

  group('signing up once is enough', () {
    const back = 'POST /api/account/return';
    const out = 'POST /api/account/signout';
    int asked(String route) => network.sent.where((s) => s == route).length;

    test('a reinstalled app finds its account, name and access', () async {
      server
        ..holder = 'user-a'
        ..names['user-a'] = 'Abebe'
        ..owners.add('user-a');
      expect(await repo().comeBack(), isTrue);
      final me = (await repo().current())!;
      expect((me.userId, me.phone, me.name), ('user-a', '+251911000001', 'Abebe'));
      expect(me.hasLifetimeAccess, isTrue);
      expect(await repo().comeBack(), isFalse, reason: 'already here');
      expect(asked(back), 1);
    });

    test('a new student is asked about once; an unanswered question again',
        () async {
      server.returnDown = true;
      expect(await repo().comeBack(), isFalse);
      server.returnDown = false;
      network.routes[back] = (_, __) => const HttpResult(404, '<html>');
      expect(await repo().comeBack(), isFalse, reason: 'an older server');
      network.routes[back] =
          (_, __) => const HttpResult(404, '{"reason":"no_account"}');
      expect(await repo().comeBack(), isFalse);
      expect(asked(back), 3);
      expect(await repo().comeBack(), isFalse);
      expect(asked(back), 3);
    });

    test('a session the server dropped comes back unnoticed', () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server
        ..holder = 'user-a'
        ..refreshTokens.clear();
      final r = repo();
      expect(await r.accessToken(), isNotNull);
      expect((await r.current())!.needsSignIn, isFalse);
      expect(await repo().accessToken(), isNotNull,
          reason: 'the new session is stored');
    });

    test('so does one this phone can no longer read', () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server.holder = 'user-a';
      wrapper.lost = true;
      final r = repo();
      expect((await r.current())!.needsSignIn, isTrue);
      expect(await r.comeBack(), isFalse, reason: 'nobody new');
      expect((await r.current())!.needsSignIn, isFalse);
    });

    test('a server that does not answer is no reason to sign in again',
        () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server
        ..refreshTokens.clear()
        ..returnDown = true;
      final r = repo();
      await expectLater(
          r.requireToken(),
          throwsA(isA<AccountApiException>()
              .having((e) => e.kind, 'kind', AccountErrorKind.network)));
      expect((await r.current())!.needsSignIn, isFalse);
      server
        ..returnDown = false
        ..holder = 'user-a';
      expect(await r.accessToken(), isNotNull);
    });

    test("never turns one student into another", () async {
      server.owners.add('user-a');
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server
        ..holder = 'user-b'
        ..refreshTokens.clear();
      final r = repo();
      expect(await r.accessToken(), isNull);
      final me = (await r.current())!;
      expect((me.userId, me.needsSignIn), ('user-a', true));
    });

    test('signing out lasts, until signing in', () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server.holder = 'user-a';
      await repo().signOut();
      await pumpEventQueue();
      expect(server.holder, isNull, reason: 'the server was told');
      server.holder = 'user-a';
      expect(await repo().comeBack(), isFalse);
      expect(asked(back), 0);
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server.refreshTokens.clear();
      expect(await repo().accessToken(), isNotNull);
    });

    test('signing out offline is told to the server later', () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server
        ..holder = 'user-a'
        ..returnDown = true;
      await repo().signOut();
      await pumpEventQueue();
      expect(await repo().current(), isNull);
      server.returnDown = false;
      expect(await repo().comeBack(), isFalse);
      expect(server.holder, isNull);
      expect(await repo().comeBack(), isFalse);
      expect((asked(out), asked(back)), (2, 0));
    });

    test('an account moved to another phone does not come back', () async {
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      server
        ..holder = 'user-a'
        ..movedAway = true;
      expect(await repo().accessToken(), isNull);
      expect(await repo().current(), isNull);
      expect(await repo().comeBack(), isFalse);
      expect(asked(out), 0, reason: 'the student did not sign out');
    });

    test('a late answer never replaces who signed in meanwhile', () async {
      server.holder = 'user-a';
      final gate = Completer<void>();
      network.gates[back] = gate.future;
      final r = repo();
      final late = r.comeBack();
      await pumpEventQueue();
      await r.signIn(phone: '+251911000002', password: 'secret-1');
      gate.complete();
      expect(await late, isFalse);
      expect((await repo().current())!.userId, 'user-b');
    });

    test('a sign-out still on its way cannot undo the next sign-in', () async {
      final r = repo();
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      final gate = Completer<void>();
      network.gates[out] = gate.future;
      await r.signOut();
      final again = r.signIn(phone: '+251911000001', password: 'secret-1');
      await pumpEventQueue();
      expect(network.sent.where((s) => s.endsWith('/signin')), hasLength(1));
      gate.complete();
      await again;
      expect(network.sent.lastIndexOf(out),
          lessThan(network.sent.lastIndexOf('POST /api/account/signin')));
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
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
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
      await r.signIn(phone: '+251911000001', password: 'secret-1');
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
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      hold('POST /api/account/refresh');
      final r = repo();
      final late = r.accessToken();
      await pumpEventQueue();
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await repo().signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000001', password: 'secret-1');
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
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      expect(await r.hasLifetimeAccess(), isTrue);

      final b = await r.signIn(phone: '+251911000002', password: 'secret-1');
      expect(b.userId, 'user-b');
      expect(b.hasLifetimeAccess, isFalse);
      expect(await db.select(db.accountEntitlements).get(), isEmpty);
    });

    test('a refund or revocation is picked up on the next sync', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      server.owners.clear();
      expect(await r.syncEntitlements(), isFalse);
      expect(await r.hasLifetimeAccess(), isFalse);
    });

    test('signing out locks paid papers and forgets the session', () async {
      server.owners.add('user-a');
      final r = repo();
      await r.signIn(phone: '+251911000001', password: 'secret-1');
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
      await r.signIn(phone: '+251911000001', password: 'secret-1');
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
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
      final token = await repo().accessToken();
      expect(token, isNotNull);
      expect(server.refreshCalls, hasLength(1));
    });

    test('a rejected refresh asks for sign-in but keeps confirmed access',
        () async {
      server.owners.add('user-a');
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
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
      await repo().signIn(phone: '+251911000001', password: 'secret-1');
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
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      final a = await p.start();
      await r.signOut();
      await r.signIn(phone: '+251911000002', password: 'secret-1');
      expect(await p.pendingOrderId(), isNull);
      await p.start();
      expect(server.keys.toSet(), hasLength(2));
      await r.signIn(phone: '+251911000001', password: 'secret-1');
      expect(await p.pendingOrderId(), a.orderId);
    });

    test('a key whose order was finished elsewhere is replaced', () async {
      final r = repo();
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
      final p = purchases(r);
      final order = await p.start();
      network.routes.remove('GET /api/purchases/${order.orderId}');
      await expectLater(
          p.refresh(order.orderId), throwsA(isA<AccountApiException>()));
      expect(await p.pendingOrderId(), isNull);
    });

    test('tapping twice reuses one idempotency key and one order', () async {
      final r = repo();
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
      final order = await purchases(r).start();
      expect(order.stage, PurchaseStage.awaitingPayment);
      expect(order.reference, startsWith('EUEE-'));
      expect(await r.hasLifetimeAccess(), isFalse);
    });

    test('reporting a transfer sends only the report fields, and grants nothing',
        () async {
      final r = repo();
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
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
      await r.signIn(phone: '+251911000002', password: 'secret-1');
      final p = purchases(r);
      final order = await p.start();
      await p.cancel(order.orderId);
      expect(await p.pendingOrderId(), isNull);
      expect(server.orderStatus[order.orderId], 'cancelled');
    });
  });
}
