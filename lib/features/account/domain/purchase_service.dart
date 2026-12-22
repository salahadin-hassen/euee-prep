import 'dart:math';

import '../../../core/database/app_database.dart';
import '../data/account_api.dart';
import 'account_repository.dart';

/// Where a purchase stands, as the server reports it.
enum PurchaseStage { pending, completed, failed, refunded, revoked, unknown }

PurchaseStage purchaseStageOf(String status) => switch (status) {
      'pending' => PurchaseStage.pending,
      'completed' => PurchaseStage.completed,
      'failed' => PurchaseStage.failed,
      'refunded' => PurchaseStage.refunded,
      'revoked' => PurchaseStage.revoked,
      _ => PurchaseStage.unknown,
    };

/// Starts the lifetime-unlock checkout and follows the order until the server
/// settles it (Decision 046).
///
/// The app never reports a payment result. It creates an order (the server
/// fixes the amount), sends the student to the provider, then reads the order
/// status that the server derived from the provider's verified webhook. Access
/// comes from [AccountRepository.syncEntitlements], never from this class.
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

  /// The order still waiting on the provider, if one was started.
  Future<String?> pendingOrderId() => _db.getSetting(_orderSetting);

  /// Creates the order, or returns the one already started: tapping "Unlock"
  /// twice, or retrying after a dropped connection, never makes two orders.
  Future<PurchaseOrder> start() async {
    final token = await _account.accessToken();
    if (token == null) {
      throw const AccountApiException(AccountErrorKind.sessionExpired);
    }
    var key = await _db.getSetting(_keySetting);
    if (key == null) {
      key = _newKey();
      await _db.setSetting(_keySetting, key);
    }
    final order = await _api.createPurchase(token, key);
    await _db.setSetting(_orderSetting, order.orderId);
    return order;
  }

  /// Reads the order's status. When it settles, the next purchase gets a new
  /// key, and a completed one refreshes access from the server.
  Future<PurchaseStage> check(String orderId) async {
    final token = await _account.accessToken();
    if (token == null) {
      throw const AccountApiException(AccountErrorKind.sessionExpired);
    }
    final stage = purchaseStageOf(await _api.orderStatus(token, orderId));
    if (stage != PurchaseStage.pending && stage != PurchaseStage.unknown) {
      await _forgetOrder();
    }
    if (stage == PurchaseStage.completed) {
      await _account.syncEntitlements();
    }
    return stage;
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
