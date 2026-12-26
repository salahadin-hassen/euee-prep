import 'dart:math';

import '../../../core/database/app_database.dart';
import '../data/account_api.dart';
import 'account_repository.dart';

/// Where an order stands, as the server reports it (docs/payments.md).
enum PurchaseStage {
  awaitingPayment,
  submitted,
  underReview,
  approved,
  rejected,
  cancelled,
  revoked,
  unknown,
}

PurchaseStage purchaseStageOf(String status) => switch (status) {
      'awaiting_payment' => PurchaseStage.awaitingPayment,
      'submitted' => PurchaseStage.submitted,
      'under_review' => PurchaseStage.underReview,
      'approved' => PurchaseStage.approved,
      'rejected' => PurchaseStage.rejected,
      'cancelled' => PurchaseStage.cancelled,
      'revoked' => PurchaseStage.revoked,
      _ => PurchaseStage.unknown,
    };

extension PurchaseOrderStage on PurchaseOrder {
  PurchaseStage get stage => purchaseStageOf(status);

  /// The order is finished: the next purchase starts a new one.
  bool get isClosed => switch (stage) {
        PurchaseStage.approved ||
        PurchaseStage.rejected ||
        PurchaseStage.cancelled ||
        PurchaseStage.revoked =>
          true,
        _ => false,
      };
}

/// Buys the lifetime unlock by manual transfer (Decision 047).
///
/// The server creates the order and fixes its amount and reference. The
/// student sends the money by Telebirr or CBE, then reports the transfer
/// here. An administrator checks it against the real account statement and
/// approves it. Access then comes from [AccountRepository.syncEntitlements];
/// nothing in this class, and nothing the student reports, unlocks a paper.
class PurchaseService {
  PurchaseService({
    required AccountApi api,
    required AccountRepository account,
    required AppDatabase db,
    Random? random,
  })  : _api = api,
        _account = account,
        _db = db,
        _random = random ?? Random.secure();

  final AccountApi _api;
  final AccountRepository _account;
  final AppDatabase _db;
  final Random _random;

  // One pair per account: an order, and the key that made it, mean nothing to
  // another student signing in on the same phone.
  static String _keySetting(String userId) => 'purchase_idempotency_key:$userId';
  static String _orderSetting(String userId) => 'purchase_order_id:$userId';

  Future<ProductOffer> offer() => _api.product();

  /// The order this account started on this phone and has not seen closed.
  Future<String?> pendingOrderId() async {
    final userId = await _userId();
    return userId == null ? null : _db.getSetting(_orderSetting(userId));
  }

  Future<String?> _userId() async => (await _account.current())?.userId;

  Future<String> _requireUserId() async =>
      await _userId() ??
      (throw const AccountApiException(AccountErrorKind.sessionExpired));

  /// Creates the order, or returns the one already open: tapping "Buy" twice,
  /// or retrying after a dropped connection, never makes two orders.
  Future<PurchaseOrder> start() async {
    final userId = await _requireUserId();
    final token = await _account.requireToken();
    PurchaseOrder order;
    try {
      order = await _api.createPurchase(token, await _savedKey(userId));
    } on AccountApiException catch (e) {
      if (e.kind != AccountErrorKind.keyAlreadyUsed) rethrow;
      // The order this key made was finished elsewhere, on another phone or
      // by an administrator. A fresh key starts the next one.
      await _forgetOrder(userId);
      order = await _api.createPurchase(token, await _savedKey(userId));
    }
    await _db.setSetting(_orderSetting(userId), order.orderId);
    return order;
  }

  Future<String> _savedKey(String userId) async {
    final saved = await _db.getSetting(_keySetting(userId));
    if (saved != null) return saved;
    final key = _newKey();
    await _db.setSetting(_keySetting(userId), key);
    return key;
  }

  /// Reads the order from the server. Once it is closed this phone forgets
  /// it; an approved order refreshes access from the server.
  Future<PurchaseOrder> refresh(String orderId) async {
    final userId = await _requireUserId();
    final PurchaseOrder order;
    try {
      order = await _api.order(await _account.requireToken(), orderId);
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.notFound) await _forgetOrder(userId);
      rethrow;
    }
    await _settle(userId, order);
    return order;
  }

  /// Reports the transfer. The order becomes "submitted"; nothing unlocks.
  Future<PurchaseOrder> submit(String orderId, PaymentReport report) async {
    final userId = await _requireUserId();
    final order = await _api.submitPayment(
        await _account.requireToken(), orderId, report);
    await _settle(userId, order);
    return order;
  }

  /// Cancels an order that has not been paid.
  Future<void> cancel(String orderId) async {
    final userId = await _requireUserId();
    await _api.cancel(await _account.requireToken(), orderId);
    await _forgetOrder(userId);
  }

  Future<void> _settle(String userId, PurchaseOrder order) async {
    if (!order.isClosed) return;
    await _forgetOrder(userId);
    if (order.stage == PurchaseStage.approved) {
      await _account.syncEntitlements();
    }
  }

  Future<void> _forgetOrder(String userId) => (_db.delete(_db.settings)
        ..where(
            (s) => s.key.isIn([_keySetting(userId), _orderSetting(userId)])))
      .go();

  String _newKey() {
    const hex = '0123456789abcdef';
    return List.generate(32, (_) => hex[_random.nextInt(16)]).join();
  }
}
