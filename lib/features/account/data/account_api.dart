import '../../../core/network/network_client.dart';

/// Why an account call failed, in terms the UI can act on.
enum AccountErrorKind {
  network,
  invalidInput,
  tooManyAttempts,
  invalidCode,
  sessionExpired,
  unavailable,
  alreadyOwned,
  server,
}

class AccountApiException implements Exception {
  const AccountApiException(this.kind, [this.message]);

  final AccountErrorKind kind;
  final String? message;

  @override
  String toString() => 'AccountApiException($kind, $message)';
}

class SessionTokens {
  const SessionTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.userId,
    this.email,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final String userId;
  final String? email;
}

class RemoteEntitlement {
  const RemoteEntitlement({
    required this.productId,
    required this.status,
    required this.grantedAt,
    this.revokedAt,
  });

  final String productId;
  final String status;
  final String grantedAt;
  final String? revokedAt;
}

/// The lifetime unlock as the server offers it. Price is null until the
/// founder sets it; [available] is false until a payment provider is live.
class ProductOffer {
  const ProductOffer({
    required this.productId,
    required this.title,
    required this.available,
    required this.testMode,
    this.priceMinor,
    this.currency,
  });

  final String productId;
  final String title;
  final bool available;
  final bool testMode;
  final int? priceMinor;
  final String? currency;
}

class PurchaseOrder {
  const PurchaseOrder({
    required this.orderId,
    required this.status,
    required this.amountMinor,
    required this.currency,
    required this.testMode,
    required this.checkoutKind,
    this.checkoutUrl,
    this.checkoutMessage,
  });

  final String orderId;
  final String status;
  final int amountMinor;
  final String currency;
  final bool testMode;

  /// `redirect` (a provider page) or `mock` (development only).
  final String checkoutKind;
  final String? checkoutUrl;
  final String? checkoutMessage;
}

/// Student account and purchase endpoints of the studio server
/// (docs/access-control.md). The app never reports a payment result: it only
/// reads the order status and entitlements the server derives from verified
/// provider events.
class AccountApi {
  AccountApi({required NetworkClient network, required String baseUrl})
      : _network = network,
        _base = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  final NetworkClient _network;
  final String _base;

  Uri _uri(String path) {
    if (_base.isEmpty) {
      throw const AccountApiException(
          AccountErrorKind.unavailable, 'API_BASE_URL is not set');
    }
    return Uri.parse('$_base$path');
  }

  Map<String, String> _bearer(String token) => {'Authorization': 'Bearer $token'};

  Future<HttpResult> _send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    try {
      return await _network.send(method, _uri(path),
          headers: headers, jsonBody: body);
    } on NetworkRequestException {
      throw const AccountApiException(AccountErrorKind.network);
    }
  }

  Never _fail(HttpResult r, {AccountErrorKind on401 = AccountErrorKind.sessionExpired}) {
    final message = r.json['error'] as String?;
    throw AccountApiException(
      switch (r.statusCode) {
        400 => AccountErrorKind.invalidInput,
        401 => on401,
        409 when r.json['reason'] == 'already_owned' =>
          AccountErrorKind.alreadyOwned,
        429 => AccountErrorKind.tooManyAttempts,
        503 => AccountErrorKind.unavailable,
        _ => AccountErrorKind.server,
      },
      message,
    );
  }

  SessionTokens _tokens(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    final access = json['access_token'];
    final refresh = json['refresh_token'];
    final id = user['id'];
    if (access is! String || refresh is! String || id is! String) {
      throw const AccountApiException(AccountErrorKind.server, 'bad session');
    }
    return SessionTokens(
      accessToken: access,
      refreshToken: refresh,
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 3600,
      userId: id,
      email: user['email'] as String?,
    );
  }

  Future<void> requestCode(String email) async {
    final r = await _send('POST', '/api/account/code', body: {'email': email});
    if (!r.isSuccess) _fail(r);
  }

  Future<SessionTokens> verifyCode(String email, String code) async {
    final r = await _send('POST', '/api/account/verify',
        body: {'email': email, 'code': code});
    if (!r.isSuccess) _fail(r, on401: AccountErrorKind.invalidCode);
    return _tokens(r.json);
  }

  Future<SessionTokens> refresh(String refreshToken) async {
    final r = await _send('POST', '/api/account/refresh',
        body: {'refresh_token': refreshToken});
    if (!r.isSuccess) _fail(r);
    return _tokens(r.json);
  }

  Future<List<RemoteEntitlement>> entitlements(String accessToken) async {
    final r = await _send('GET', '/api/me/entitlements',
        headers: _bearer(accessToken));
    if (!r.isSuccess) _fail(r);
    final list = r.json['entitlements'];
    if (list is! List) {
      throw const AccountApiException(AccountErrorKind.server);
    }
    return [
      for (final e in list.whereType<Map<String, dynamic>>())
        RemoteEntitlement(
          productId: e['product_id'] as String,
          status: e['status'] as String,
          grantedAt: e['granted_at'] as String,
          revokedAt: e['revoked_at'] as String?,
        ),
    ];
  }

  Future<ProductOffer> product() async {
    final r = await _send('GET', '/api/purchases/product');
    if (!r.isSuccess) _fail(r);
    final j = r.json;
    return ProductOffer(
      productId: j['product_id'] as String? ?? 'all_papers_lifetime',
      title: j['title'] as String? ?? 'All papers, lifetime access',
      available: j['available'] == true,
      testMode: j['test_mode'] == true,
      priceMinor: (j['price_minor'] as num?)?.toInt(),
      currency: j['currency'] as String?,
    );
  }

  Future<PurchaseOrder> createPurchase(
      String accessToken, String idempotencyKey) async {
    final r = await _send('POST', '/api/purchases',
        headers: _bearer(accessToken),
        body: {'idempotency_key': idempotencyKey});
    if (!r.isSuccess) _fail(r);
    final j = r.json;
    final checkout = j['checkout'] as Map<String, dynamic>? ?? const {};
    return PurchaseOrder(
      orderId: j['order_id'] as String,
      status: j['status'] as String,
      amountMinor: (j['amount_minor'] as num).toInt(),
      currency: j['currency'] as String,
      testMode: j['test_mode'] == true,
      checkoutKind: checkout['kind'] as String? ?? 'unknown',
      checkoutUrl: checkout['url'] as String?,
      checkoutMessage: checkout['message'] as String?,
    );
  }

  Future<String> orderStatus(String accessToken, String orderId) async {
    final r = await _send('GET', '/api/purchases/${Uri.encodeComponent(orderId)}',
        headers: _bearer(accessToken));
    if (!r.isSuccess) _fail(r);
    return r.json['status'] as String? ?? 'unknown';
  }
}
