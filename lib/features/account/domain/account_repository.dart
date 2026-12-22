import '../data/account_api.dart';
import '../data/account_local_store.dart';

/// The lifetime unlock's product id; the only one the app knows about.
const String lifetimeProductId = 'all_papers_lifetime';

/// Who is signed in, for the account screen.
class AccountSummary {
  const AccountSummary({
    required this.userId,
    required this.email,
    required this.hasLifetimeAccess,
    required this.needsSignIn,
  });

  final String userId;
  final String? email;

  /// From the cache of the server's last answer: holds offline.
  final bool hasLifetimeAccess;

  /// The stored session can no longer be refreshed (expired, revoked or
  /// unreadable on this phone). Access already confirmed stays; restoring on a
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
  })  : _api = api,
        _store = store,
        _now = now ?? DateTime.now;

  final AccountApi _api;
  final AccountLocalStore _store;
  final DateTime Function() _now;

  String? _accessToken;
  String? _accessUserId;
  DateTime? _accessExpiry;
  bool _refreshRejected = false;
  Future<String?>? _refreshing;

  Future<AccountSummary?> current() async {
    final session = await _store.session();
    if (session == null) return null;
    return AccountSummary(
      userId: session.userId,
      email: session.email,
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

  /// [phone] must already be normalised (see [normalisePhone]). It is sent
  /// for the record only: no SMS is ever sent to it.
  Future<void> requestCode(String email, String phone) =>
      _api.requestCode(email.trim(), phone);

  /// Signs in with the emailed code, then restores access from the server.
  /// Signing in as someone else replaces the previous account and its access.
  Future<AccountSummary> signIn(String email, String phone, String code) async {
    final tokens = await _api.verifyCode(email.trim(), phone, code.trim());
    final previous = await _store.session();
    if (previous != null && previous.userId != tokens.userId) {
      await _store.clear();
    }
    await _adopt(tokens);
    try {
      await syncEntitlements();
    } on AccountApiException {
      // Signed in, but access could not be read yet: the account screen
      // offers "Check again".
    }
    return (await current())!;
  }

  Future<void> signOut() async {
    _forgetToken();
    _refreshRejected = false;
    await _store.clear();
  }

  /// A valid access token, refreshing it when needed; null when signed out,
  /// offline, or the session can no longer be refreshed.
  Future<String?> accessToken() async {
    final session = await _store.session();
    if (session == null) return null;
    final expiry = _accessExpiry;
    if (_accessToken != null &&
        _accessUserId == session.userId &&
        expiry != null &&
        _now().isBefore(expiry)) {
      return _accessToken;
    }
    final token = session.refreshToken;
    if (token == null || _refreshRejected) return null;
    return _refreshing ??= _refresh(token).whenComplete(() => _refreshing = null);
  }

  Future<String?> _refresh(String refreshToken) async {
    try {
      final tokens = await _api.refresh(refreshToken);
      await _adopt(tokens);
      return tokens.accessToken;
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.sessionExpired ||
          e.kind == AccountErrorKind.invalidInput) {
        _refreshRejected = true;
      }
      return null;
    }
  }

  Future<void> _adopt(SessionTokens tokens) async {
    _refreshRejected = false;
    _accessToken = tokens.accessToken;
    _accessUserId = tokens.userId;
    // Renew a minute early so a token never expires mid-download.
    final life = tokens.expiresIn > 120 ? tokens.expiresIn - 60 : tokens.expiresIn ~/ 2;
    _accessExpiry = _now().add(Duration(seconds: life));
    await _store.saveSession(
      userId: tokens.userId,
      email: tokens.email,
      refreshToken: tokens.refreshToken,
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
    final session = await _store.session();
    if (session == null) return false;
    final token = await accessToken();
    if (token == null) {
      throw const AccountApiException(AccountErrorKind.sessionExpired);
    }
    final List<RemoteEntitlement> remote;
    try {
      remote = await _api.entitlements(token);
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.sessionExpired) _forgetToken();
      rethrow;
    }
    await _store.replaceEntitlements(session.userId, [
      for (final e in remote)
        (
          productId: e.productId,
          status: e.status,
          grantedAt: e.grantedAt,
          revokedAt: e.revokedAt,
        ),
    ]);
    return _store.hasActive(session.userId, lifetimeProductId);
  }
}
