import 'dart:async';

import '../data/account_api.dart';
import '../data/account_local_store.dart';

/// The lifetime unlock's product id; the only one the app knows about.
const String lifetimeProductId = 'all_papers_lifetime';

/// Who is signed in, for the account screen.
class AccountSummary {
  const AccountSummary({
    required this.userId,
    required this.phone,
    this.name,
    required this.hasLifetimeAccess,
    required this.needsSignIn,
  });

  final String userId;
  final String? phone;
  final String? name;

  /// From the cache of the server's last answer: holds offline.
  final bool hasLifetimeAccess;

  /// The stored session can no longer be refreshed (expired, revoked or
  /// unreadable on this phone) and the server did not know this phone either,
  /// or was not asked yet (see [AccountRepository.comeBack]). Access already confirmed stays; restoring on a
  /// new download needs a fresh sign-in.
  final bool needsSignIn;
}

/// Student sign-in, restore and offline entitlement (Decision 046).
///
/// Access is only ever recorded from the server's entitlement list. Nothing
/// the app does locally (a checkout screen closing, a payment page saying
/// "success") grants it.
class AccountRepository {
  AccountRepository({
    required AccountApi api,
    required AccountLocalStore store,
    DateTime Function()? now,
    void Function()? onChanged,
  })  : _api = api,
        _store = store,
        _onChanged = onChanged,
        _now = now ?? DateTime.now;

  final AccountApi _api;
  final AccountLocalStore _store;
  final DateTime Function() _now;

  /// Called after the stored account or its access was written, so screens
  /// update even when the one that asked has been closed.
  final void Function()? _onChanged;

  String? _accessToken;
  String? _accessUserId;
  DateTime? _accessExpiry;
  bool _refreshRejected = false;
  Future<String>? _refreshing;
  Future<void>? _signingOut;

  /// Goes up at every sign-in and sign-out. An answer that was asked for under
  /// an older number belongs to a session that has ended and is dropped.
  int _generation = 0;

  Future<AccountSummary?> current() async {
    final session = await _store.session();
    if (session == null) return null;
    return AccountSummary(
      userId: session.userId,
      phone: session.phone,
      name: session.name,
      hasLifetimeAccess: await _store.hasActive(session.userId, lifetimeProductId),
      needsSignIn: session.refreshToken == null || _refreshRejected,
    );
  }

  /// Offline answer: the signed-in account's cached unlock.
  Future<bool> hasLifetimeAccess() async {
    final session = await _store.session();
    if (session == null) return false;
    return _store.hasActive(session.userId, lifetimeProductId);
  }

  /// [phone] must already be normalised (see [normalisePhone]). Nothing is
  /// sent to it.
  Future<AccountSummary> signUp(
          {required String name,
          required String phone,
          required String password}) async {
    await _signOutSettled();
    return _enter(
        await _api.signUp(name: name, phone: phone, password: password), phone);
  }

  /// Signs in, then restores access from the server. Signing in as someone
  /// else replaces the previous account and its access.
  Future<AccountSummary> signIn(
          {required String phone, required String password}) async {
    await _signOutSettled();
    return _enter(await _api.signIn(phone: phone, password: password), phone);
  }

  /// Once at every start of the app: signs this phone's own account back in
  /// without a password (Decision 068), after a reinstall or when the stored
  /// session is of no use. True when a phone without an account now has one.
  /// Never throws: whatever fails is tried again at the next start.
  Future<bool> comeBack() async {
    try {
      if (await _store.session() case final session?) {
        if (session.refreshToken == null) await requireToken();
        return false;
      }
      switch (await _store.noReturn()) {
        case NoReturn.signingOut:
          await _tellSignedOut();
          return false;
        case NoReturn.settled:
          return false;
        case null:
      }
      final generation = _generation;
      final SessionTokens tokens;
      try {
        tokens = await _api.comeBack();
      } on AccountApiException catch (e) {
        if (e.kind == AccountErrorKind.noAccount && generation == _generation) {
          await _store.setNoReturn(NoReturn.settled);
        }
        return false;
      }
      if (generation != _generation) return false;
      await _enter(tokens, tokens.phone);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<AccountSummary> _enter(SessionTokens tokens, String? phone) async {
    final generation = _startGeneration();
    final previous = await _store.session();
    if (previous != null && previous.userId != tokens.userId) {
      await _store.clear();
    }
    await _adopt(tokens, generation, phone: phone);
    _onChanged?.call();
    try {
      await syncEntitlements();
    } on AccountApiException {
      // Signed in, but access could not be read yet: the account screen
      // offers "Check again".
    }
    return await current() ??
        (throw const AccountApiException(AccountErrorKind.sessionExpired));
  }

  /// Done as soon as the phone has forgotten the account. The server hears of
  /// it after that, now or at a later start of the app.
  Future<void> signOut() async {
    _startGeneration();
    // First, so an app closed halfway does not sign the student back in.
    await _store.setNoReturn(NoReturn.signingOut);
    await _forget();
    unawaited(_tellSignedOut());
  }

  Future<void> _forget() async {
    _startGeneration();
    await _store.clear();
    _onChanged?.call();
  }

  Future<void> _tellSignedOut() {
    final generation = _generation;
    return _signingOut = () async {
      try {
        await _api.signOut();
        if (generation == _generation) {
          await _store.setNoReturn(NoReturn.settled);
        }
      } catch (_) {
        // Still marked as signing out, so the next start tries again.
      }
    }();
  }

  /// A sign-out that reached the server after the next sign-in would undo
  /// part of it.
  Future<void> _signOutSettled() async =>
      _signingOut?.timeout(const Duration(seconds: 5), onTimeout: () {});

  /// The account now lives on another phone: this one forgets it, and the paid
  /// papers here lock.
  Future<void> _leave(int generation) async {
    if (generation == _generation) await _forget();
  }

  int _startGeneration() {
    _forgetToken();
    _refreshRejected = false;
    _refreshing = null;
    return ++_generation;
  }

  /// A valid access token, refreshing it when needed; null when signed out,
  /// offline, or the session can no longer be refreshed. For requests that
  /// also work without one; see [requireToken].
  Future<String?> accessToken() async {
    try {
      return await requireToken();
    } on AccountApiException {
      return null;
    }
  }

  /// A valid access token. Throws [AccountApiException]: sessionExpired only
  /// when the student really has to sign in, and the actual reason (offline,
  /// too many attempts, server trouble) when trying again later is enough.
  Future<String> requireToken() async {
    final session = await _store.session();
    final expiry = _accessExpiry;
    final cached = _accessToken;
    if (session != null &&
        cached != null &&
        _accessUserId == session.userId &&
        expiry != null &&
        _now().isBefore(expiry)) {
      return cached;
    }
    if (session == null || _refreshRejected) {
      throw const AccountApiException(AccountErrorKind.sessionExpired);
    }
    final running = _refreshing;
    if (running != null) return running;
    late final Future<String> started;
    final token = session.refreshToken;
    started = (token == null
            ? _comeBackAs(session.userId, _generation)
            : _refresh(token, session.userId, _generation))
        .whenComplete(() {
      if (identical(_refreshing, started)) _refreshing = null;
    });
    return _refreshing = started;
  }

  Future<String> _refresh(
      String refreshToken, String userId, int generation) async {
    final SessionTokens tokens;
    try {
      tokens = await _api.refresh(refreshToken);
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.otherPhone) await _leave(generation);
      final isRejected = e.kind == AccountErrorKind.sessionExpired ||
          e.kind == AccountErrorKind.invalidInput;
      if (e.kind == AccountErrorKind.unavailable) {
        // "Unavailable" is worded for buying; here the server is just down.
        throw const AccountApiException(AccountErrorKind.server);
      }
      if (!isRejected) rethrow;
      if (generation != _generation) {
        throw const AccountApiException(AccountErrorKind.sessionExpired);
      }
      return _comeBackAs(userId, generation);
    }
    return _accept(tokens, generation);
  }

  /// A new session for the account already on this phone, whose own is lost.
  Future<String> _comeBackAs(String userId, int generation) async {
    SessionTokens? tokens;
    try {
      tokens = await _api.comeBack();
    } on AccountApiException catch (e) {
      switch (e.kind) {
        // notFound: a server from before Decision 068.
        case AccountErrorKind.noAccount ||
              AccountErrorKind.notFound ||
              AccountErrorKind.sessionExpired ||
              AccountErrorKind.invalidInput:
          break;
        case AccountErrorKind.unavailable:
          throw const AccountApiException(AccountErrorKind.server);
        default:
          rethrow;
      }
    }
    if (tokens != null && tokens.userId == userId) {
      return _accept(tokens, generation);
    }
    // None, or someone else who shares this phone.
    if (generation == _generation) {
      _refreshRejected = true;
      _onChanged?.call();
    }
    throw const AccountApiException(AccountErrorKind.sessionExpired);
  }

  Future<String> _accept(SessionTokens tokens, int generation) async {
    if (generation == _generation) await _adopt(tokens, generation);
    // Signed out, or in as someone else, while waiting.
    if (generation != _generation) {
      throw const AccountApiException(AccountErrorKind.sessionExpired);
    }
    return tokens.accessToken;
  }

  Future<void> _adopt(SessionTokens tokens, int generation,
      {String? phone}) async {
    _refreshRejected = false;
    _accessToken = tokens.accessToken;
    _accessUserId = tokens.userId;
    // Renew a minute early so a token never expires mid-download.
    final life = tokens.expiresIn > 120 ? tokens.expiresIn - 60 : tokens.expiresIn ~/ 2;
    _accessExpiry = _now().add(Duration(seconds: life));
    await _store.saveSession(
      userId: tokens.userId,
      phone: phone ?? (await _store.session())?.phone,
      name: tokens.name,
      refreshToken: tokens.refreshToken,
      isCurrent: () => generation == _generation,
    );
  }

  void _forgetToken() {
    _accessToken = null;
    _accessUserId = null;
    _accessExpiry = null;
  }

  /// Asks the server what this account owns and caches the answer. Returns
  /// whether it has the lifetime unlock. Throws [AccountApiException] when the
  /// server cannot be asked (the cache is then left as it was).
  Future<bool> syncEntitlements() async {
    final generation = _generation;
    final session = await _store.session();
    if (session == null) return false;
    final token = await requireToken();
    final List<RemoteEntitlement> remote;
    try {
      remote = await _api.entitlements(token);
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.otherPhone) await _leave(generation);
      if (e.kind == AccountErrorKind.sessionExpired &&
          generation == _generation) {
        _forgetToken();
      }
      rethrow;
    }
    await _store.replaceEntitlements(
      session.userId,
      [
        for (final e in remote)
          (
            productId: e.productId,
            status: e.status,
            grantedAt: e.grantedAt,
            revokedAt: e.revokedAt,
          ),
      ],
      isCurrent: () => generation == _generation,
    );
    if (generation == _generation) _onChanged?.call();
    return hasLifetimeAccess();
  }
}
