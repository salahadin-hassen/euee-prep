import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/content_cipher.dart';
import '../../../core/security/content_protection.dart';

/// The signed-in account as stored on this phone.
class StoredSession {
  const StoredSession({
    required this.userId,
    required this.phone,
    required this.name,
    required this.refreshToken,
  });

  final String userId;

  /// What the student signs in with. Kept in the column named `email`, which
  /// held an address until Decision 064.
  final String? phone;

  /// Null for an account signed in before the app kept names.
  final String? name;

  /// Null when the stored token cannot be read on this phone (the database was
  /// restored from another phone, whose Keystore key did not come with it).
  /// The student then signs in again; nothing else is lost.
  final String? refreshToken;
}

/// Why the server is not asked for this phone's account (Decision 068).
enum NoReturn {
  /// The student signed out, and the server does not know yet.
  signingOut,

  /// The student signed out, or there never was an account.
  settled,
}

/// Session and entitlement rows (Decision 046). The refresh token is sealed
/// with the device key when the phone has a Keystore; the access token is
/// never written down.
class AccountLocalStore {
  AccountLocalStore(this._db, {ContentProtection? protection})
      : _protection = protection;

  final AppDatabase _db;
  final ContentProtection? _protection;

  static const int _row = 1;
  static const String _nameKey = 'account_name';
  static const String _noReturnKey = 'account_no_return';
  static String _context(String userId) => 'session|refresh|$userId';

  Future<StoredSession?> session() async {
    final row = await (_db.select(_db.accountSessions)
          ..where((s) => s.id.equals(_row)))
        .getSingleOrNull();
    if (row == null) return null;
    String? token = row.refreshToken;
    if (ContentCipher.isSealed(token)) {
      final cipher = await _protection?.cipher();
      try {
        token = cipher?.open(token, _context(row.userId));
      } on ContentSealException {
        token = null;
      }
    }
    return StoredSession(
      userId: row.userId,
      phone: row.email,
      name: await _db.getSetting(_nameKey),
      refreshToken: token,
    );
  }

  /// Writes nothing when [isCurrent] says the student has signed out, or in
  /// again, since the tokens were asked for. It is asked inside the
  /// transaction, so a sign-out that comes later also clears this row.
  Future<void> saveSession({
    required String userId,
    required String? phone,
    required String? name,
    required String refreshToken,
    bool Function()? isCurrent,
  }) async {
    final cipher = await _protection?.cipher();
    final stored =
        cipher == null ? refreshToken : cipher.seal(refreshToken, _context(userId));
    await _db.transaction(() async {
      if (!(isCurrent?.call() ?? true)) return;
      await _db.into(_db.accountSessions).insertOnConflictUpdate(
            AccountSessionsCompanion.insert(
              id: const Value(_row),
              userId: userId,
              email: Value(phone),
              refreshToken: stored,
              signedInAt: DateTime.now().toUtc().toIso8601String(),
            ),
          );
      if (name != null) await _db.setSetting(_nameKey, name);
      await _deleteSetting(_noReturnKey);
    });
  }

  /// Forgets the account and every cached entitlement.
  Future<void> clear() => _db.transaction(() async {
        await _db.delete(_db.accountSessions).go();
        await _db.delete(_db.accountEntitlements).go();
        await _deleteSetting(_nameKey);
      });

  Future<void> _deleteSetting(String key) =>
      (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();

  /// Null when the server may be asked. The next sign-in clears it.
  Future<NoReturn?> noReturn() async =>
      NoReturn.values.asNameMap()[await _db.getSetting(_noReturnKey)];

  Future<void> setNoReturn(NoReturn reason) =>
      _db.setSetting(_noReturnKey, reason.name);

  /// Replaces the cache with the server's answer for [userId]; rows of any
  /// other account are dropped, so switching accounts never carries access over.
  Future<void> replaceEntitlements(
    String userId,
    List<({String productId, String status, String grantedAt, String? revokedAt})>
        rows, {
    bool Function()? isCurrent,
  }) {
    final now = DateTime.now().toUtc().toIso8601String();
    return _db.transaction(() async {
      if (!(isCurrent?.call() ?? true)) return;
      await _db.delete(_db.accountEntitlements).go();
      for (final r in rows) {
        await _db.into(_db.accountEntitlements).insert(
              AccountEntitlementsCompanion.insert(
                userId: userId,
                productId: r.productId,
                status: r.status,
                grantedAt: r.grantedAt,
                revokedAt: Value(r.revokedAt),
                syncedAt: now,
              ),
            );
      }
    });
  }

  Future<bool> hasActive(String userId, String productId) async {
    final row = await (_db.select(_db.accountEntitlements)
          ..where((e) =>
              e.userId.equals(userId) &
              e.productId.equals(productId) &
              e.status.equals('active')))
        .getSingleOrNull();
    return row != null;
  }
}
