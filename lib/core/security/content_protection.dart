import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'content_cipher.dart';
import 'key_wrapper.dart';

/// Where the content key comes from, and which packs are sealed
/// (Decision 046).
///
/// One random 256-bit content key per install, stored only wrapped by the
/// Keystore. Every paper's question text, choices, explanations and figures
/// are sealed with it, free papers included; papers stored in plain text by
/// older versions are sealed once at launch.
class ContentProtection {
  ContentProtection(this._db, this._wrapper, {Random? random})
      : _random = random ?? Random.secure();

  static const String _keyName = 'content-v1';

  final AppDatabase _db;
  final KeyWrapper _wrapper;
  final Random _random;
  Future<ContentCipher?>? _cipher;

  /// True when a stored key could not be unwrapped (the database came from
  /// another phone) and a new one replaced it. Content sealed with the old key
  /// is unreadable here until the paper is downloaded again.
  bool keyReplaced = false;

  /// The cipher, or null when this phone has no Keystore (content is then
  /// stored unsealed, as before this feature).
  Future<ContentCipher?> cipher() => _cipher ??= _loadCipher();

  Future<ContentCipher?> _loadCipher() async {
    final row = await (_db.select(_db.deviceKeys)
          ..where((k) => k.name.equals(_keyName)))
        .getSingleOrNull();
    try {
      if (row != null) {
        try {
          final key = await _wrapper.unwrap(base64Decode(row.wrapped));
          return ContentCipher(key, random: _random);
        } on KeyUnwrapException {
          keyReplaced = true;
        }
      }
      final key = Uint8List.fromList(
        List<int>.generate(32, (_) => _random.nextInt(256)),
      );
      final wrapped = await _wrapper.wrap(key);
      await _db.into(_db.deviceKeys).insertOnConflictUpdate(
            DeviceKeysCompanion.insert(
              name: _keyName,
              wrapped: base64Encode(wrapped),
              createdAt: DateTime.now().toUtc().toIso8601String(),
            ),
          );
      return ContentCipher(key, random: _random);
    } on KeystoreUnavailableException {
      return null;
    }
  }
}
