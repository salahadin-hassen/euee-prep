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

  static const String _keySetting = 'purchase_idempotency_key';
  static const String _orderSetting = 'purchase_order_id';

  Future<ProductOffer> offer() => _api.product();

  /// The order this phone started and has not seen closed, if any.
  Future<String?> pendingOrderId() => _db.getSetting(_orderSetting);

  Future<String> _token() async {
    final token = await _account.accessToken();
    if (token == null) {
      throw const AccountApiException(AccountErrorKind.sessionExpired);
    }
    return token;
  }

  /// Creates the order, or returns the one already open: tapping "Buy" twice,
  /// or retrying after a dropped connection, never makes two orders.
  Future<PurchaseOrder> start() async {
    final token = await _token();
    var key = await _db.getSetting(_keySetting);
    if (key == null) {
      key = _newKey();
      await _db.setSetting(_keySetting, key);
    }
    final order = await _api.createPurchase(token, key);
    await _db.setSetting(_orderSetting, order.orderId);
    return order;
  }

  /// Reads the order from the server. Once it is closed this phone forgets
  /// it; an approved order refreshes access from the server.
  Future<PurchaseOrder> refresh(String orderId) async {
    final order = await _api.order(await _token(), orderId);
    await _settle(order);
    return order;
  }

  /// Reports the transfer. The order becomes "submitted"; nothing unlocks.
  Future<PurchaseOrder> submit(String orderId, PaymentReport report) async {
    final order = await _api.submitPayment(await _token(), orderId, report);
    await _settle(order);
    return order;
  }

  /// Cancels an order that has not been paid.
  Future<void> cancel(String orderId) async {
    await _api.cancel(await _token(), orderId);
    await _forgetOrder();
  }

  Future<void> _settle(PurchaseOrder order) async {
    if (!order.isClosed) return;
    await _forgetOrder();
    if (order.stage == PurchaseStage.approved) {
      await _account.syncEntitlements();
    }
  }

  Future<void> _forgetOrder() => _db.transaction(() async {
        await (_db.delete(_db.settings)
              ..where((s) => s.key.isIn([_keySetting, _orderSetting])))
            .go();
      });

  String _newKey() {
    const hex = '0123456789abcdef';
    return List.generate(32, (_) => hex[_random.nextInt(16)]).join();
  }
}
