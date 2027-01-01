import '../../../core/network/network_client.dart';

/// Why an account call failed, in terms the UI can act on.
enum AccountErrorKind {
  network,
  invalidInput,
  tooManyAttempts,
  wrongPassword,

  /// Someone already signed up with this number.
  numberTaken,

  /// The account is unlocked and lives on another phone; support can move it.
  otherPhone,

  /// No account is signed in on this phone, as far as the server knows.
  noAccount,

  /// Sign-in is not answering, or answered only halfway; the message says.
  signInUnavailable,
  sessionExpired,
  unavailable,
  alreadyOwned,

  /// The server refused the step (order closed, reference already used);
  /// its message says why.
  conflict,

  /// No such order for this account.
  notFound,

  /// The idempotency key made an order that is already finished.
  keyAlreadyUsed,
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
    this.name,
    this.phone,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final String userId;

  /// Null when the server could not read it.
  final String? name;

  /// Sent only by [AccountApi.comeBack], where the student typed no number.
  final String? phone;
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

/// Where a student can send the money. Every detail comes from the server,
/// set by the founder in the studio; the app holds no account numbers.
class PaymentMethod {
  const PaymentMethod({
    required this.id,
    required this.displayName,
    required this.accountName,
    required this.accountNumber,
    this.instructions,
  });

  final String id;
  final String displayName;
  final String accountName;
  final String accountNumber;
  final String? instructions;
}

/// The lifetime unlock as the server offers it. [available] is false, and
/// [paymentMethods] empty, until the founder sets a price and an account.
class ProductOffer {
  const ProductOffer({
    required this.productId,
    required this.title,
    required this.available,
    this.priceMinor,
    this.currency,
    this.paymentMethods = const [],
  });

  final String productId;
  final String title;
  final bool available;
  final int? priceMinor;
  final String? currency;
  final List<PaymentMethod> paymentMethods;
}

/// An order as the student sees it. The amount, currency and reference are
/// the server's; the app only displays them.
class PurchaseOrder {
  const PurchaseOrder({
    required this.orderId,
    required this.reference,
    required this.status,
    required this.amountMinor,
    required this.currency,
    this.paymentMethod,
    this.transactionReference,
    this.declaredAmountMinor,
    this.paidAt,
    this.rejectionReason,
  });

  final String orderId;
  final String reference;
  final String status;
  final int amountMinor;
  final String currency;
  final String? paymentMethod;
  final String? transactionReference;
  final int? declaredAmountMinor;
  final String? paidAt;
  final String? rejectionReason;

  factory PurchaseOrder.fromJson(Map<String, dynamic> j) {
    final id = j['order_id'];
    final reference = j['reference'];
    final status = j['status'];
    final amount = j['amount_minor'];
    final currency = j['currency'];
    if (id is! String || reference is! String || status is! String ||
        amount is! num || currency is! String) {
      throw const AccountApiException(AccountErrorKind.server, 'bad order');
    }
    return PurchaseOrder(
      orderId: id,
      reference: reference,
      status: status,
      amountMinor: amount.toInt(),
      currency: currency,
      paymentMethod: j['payment_method'] as String?,
      transactionReference: j['transaction_reference'] as String?,
      declaredAmountMinor: (j['declared_amount_minor'] as num?)?.toInt(),
      paidAt: j['paid_at'] as String?,
      rejectionReason: j['rejection_reason'] as String?,
    );
  }
}

/// What the student reports after sending money. Never a PIN, password or
/// one-time code: there is no field for one.
class PaymentReport {
  const PaymentReport({
    required this.method,
    required this.transactionReference,
    required this.amountMinor,
    required this.paidAt,
    this.payerName,
  });

  final String method;
  final String transactionReference;
  final int amountMinor;
  final DateTime paidAt;
  final String? payerName;

  Map<String, Object?> toJson() => {
        'payment_method': method,
        'transaction_reference': transactionReference,
        'amount_minor': amountMinor,
        'paid_at': paidAt.toUtc().toIso8601String(),
        if (payerName != null && payerName!.trim().isNotEmpty)
          'payer_name': payerName!.trim(),
      };
}

/// Student account and purchase endpoints of the studio server
/// (docs/access-control.md, docs/payments.md). The app reports a transfer the
/// student made; only an administrator, after checking the account statement,
/// approves it. Access comes from the entitlement list alone.
class AccountApi {
  AccountApi({
    required NetworkClient network,
    required String baseUrl,
    Future<String?> Function()? deviceId,
  })  : _network = network,
        _deviceId = deviceId,
        _base = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  final NetworkClient _network;
  final String _base;

  /// Which phone this is. Sent only where an account is involved.
  final Future<String?> Function()? _deviceId;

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
    final isAccountCall = headers.containsKey('Authorization') ||
        path.startsWith('/api/account/');
    final device = isAccountCall ? await _deviceId?.call() : null;
    try {
      return await _network.send(method, _uri(path),
          headers: {...headers, if (device != null) 'X-Device-Id': device},
          jsonBody: body);
    } on NetworkRequestException {
      throw const AccountApiException(AccountErrorKind.network);
    }
  }

  Never _fail(
    HttpResult r, {
    AccountErrorKind on401 = AccountErrorKind.sessionExpired,
    AccountErrorKind on503 = AccountErrorKind.unavailable,
  }) {
    final message = r.json['error'] as String?;
    throw AccountApiException(
      switch (r.statusCode) {
        400 => AccountErrorKind.invalidInput,
        401 => on401,
        403 when r.json['reason'] == 'other_phone' =>
          AccountErrorKind.otherPhone,
        409 when r.json['reason'] == 'number_taken' =>
          AccountErrorKind.numberTaken,
        409 when r.json['reason'] == 'already_owned' =>
          AccountErrorKind.alreadyOwned,
        409 when r.json['reason'] == 'idempotency_conflict' =>
          AccountErrorKind.keyAlreadyUsed,
        404 when r.json['reason'] == 'no_account' => AccountErrorKind.noAccount,
        404 => AccountErrorKind.notFound,
        409 => AccountErrorKind.conflict,
        429 => AccountErrorKind.tooManyAttempts,
        503 => on503,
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
      name: user['name'] as String?,
      phone: user['phone'] as String?,
    );
  }

  Future<SessionTokens> signUp(
          {required String name,
          required String phone,
          required String password}) =>
      _enter('signup', {'name': name, 'phone': phone, 'password': password});

  Future<SessionTokens> signIn(
          {required String phone, required String password}) =>
      _enter('signin', {'phone': phone, 'password': password});

  Future<SessionTokens> _enter(String path, Map<String, String> body) async {
    final r = await _send('POST', '/api/account/$path', body: body);
    if (!r.isSuccess) {
      _fail(r,
          on401: AccountErrorKind.wrongPassword,
          on503: AccountErrorKind.signInUnavailable);
    }
    return _tokens(r.json);
  }

  Future<SessionTokens> refresh(String refreshToken) async {
    final r = await _send('POST', '/api/account/refresh',
        body: {'refresh_token': refreshToken});
    if (!r.isSuccess) _fail(r);
    return _tokens(r.json);
  }

  /// The account this phone holds, without its password (Decision 068).
  /// Throws noAccount when there is none, or the student signed out here.
  Future<SessionTokens> comeBack() async {
    final r = await _send('POST', '/api/account/return');
    if (!r.isSuccess) _fail(r);
    return _tokens(r.json);
  }

  /// Ends [comeBack] on this phone until the next sign-in.
  Future<void> signOut() async {
    final r = await _send('POST', '/api/account/signout');
    if (!r.isSuccess) _fail(r);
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
    final methods = j['payment_methods'];
    return ProductOffer(
      productId: j['product_id'] as String? ?? 'all_papers_lifetime',
      title: j['title'] as String? ?? 'All papers, lifetime access',
      available: j['available'] == true,
      priceMinor: (j['price_minor'] as num?)?.toInt(),
      currency: j['currency'] as String?,
      paymentMethods: [
        if (methods is List)
          for (final m in methods.whereType<Map<String, dynamic>>())
            if (m['id'] is String &&
                m['account_name'] is String &&
                m['account_number'] is String)
              PaymentMethod(
                id: m['id'] as String,
                displayName: m['display_name'] as String? ?? m['id'] as String,
                accountName: m['account_name'] as String,
                accountNumber: m['account_number'] as String,
                instructions: m['instructions'] as String?,
              ),
      ],
    );
  }

  Future<PurchaseOrder> createPurchase(
      String accessToken, String idempotencyKey) async {
    final r = await _send('POST', '/api/purchases',
        headers: _bearer(accessToken),
        body: {'idempotency_key': idempotencyKey});
    if (!r.isSuccess) _fail(r);
    return PurchaseOrder.fromJson(r.json);
  }

  Future<PurchaseOrder> order(String accessToken, String orderId) async {
    final r = await _send('GET', '/api/purchases/${Uri.encodeComponent(orderId)}',
        headers: _bearer(accessToken));
    if (!r.isSuccess) _fail(r);
    return PurchaseOrder.fromJson(r.json);
  }

  Future<PurchaseOrder> submitPayment(
      String accessToken, String orderId, PaymentReport report) async {
    final r = await _send(
        'POST', '/api/purchases/${Uri.encodeComponent(orderId)}/submit',
        headers: _bearer(accessToken), body: report.toJson());
    if (!r.isSuccess) _fail(r);
    return PurchaseOrder.fromJson(r.json);
  }

  Future<void> cancel(String accessToken, String orderId) async {
    final r = await _send(
        'POST', '/api/purchases/${Uri.encodeComponent(orderId)}/cancel',
        headers: _bearer(accessToken));
    if (!r.isSuccess) _fail(r);
  }
}
