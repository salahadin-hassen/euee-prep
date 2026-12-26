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
  ContentProtection(
    this._db,
    this._wrapper, {
    Random? random,
    Duration retryDelay = const Duration(milliseconds: 200),
  })  : _random = random ?? Random.secure(),
        _retryDelay = retryDelay;

  static const String _keyName = 'content-v1';

  final AppDatabase _db;
  final KeyWrapper _wrapper;
  final Random _random;
  final Duration _retryDelay;
  Future<ContentCipher?>? _cipher;

  /// True when a stored key could not be unwrapped (the database came from
  /// another phone) and a new one replaced it. Content sealed with the old key
  /// is unreadable here until the paper is downloaded again.
  bool keyReplaced = false;

  /// The cipher, or null when this phone has no Keystore (content is then
  /// stored unsealed, as before this feature). Only a cipher is remembered:
  /// after a failure the next call asks the Keystore again.
  Future<ContentCipher?> cipher() {
    final loading = _cipher;
    if (loading != null) return loading;
    late final Future<ContentCipher?> started;
    void forget() {
      if (identical(_cipher, started)) _cipher = null;
    }

    started = _loadCipher().then(
      (cipher) {
        if (cipher == null) forget();
        return cipher;
      },
      onError: (Object e, StackTrace s) {
        forget();
        Error.throwWithStackTrace(e, s);
      },
    );
    return _cipher = started;
  }

  /// A Keystore that is busy, just after the phone started for example, is
  /// asked twice more before giving up.
  Future<Uint8List> _unwrap(Uint8List wrapped) async {
    for (var attempt = 1;; attempt++) {
      try {
        return await _wrapper.unwrap(wrapped);
      } on KeystoreUnavailableException {
        if (attempt == 3) rethrow;
        await Future<void>.delayed(_retryDelay);
      }
    }
  }

  Future<ContentCipher?> _loadCipher() async {
    final row = await (_db.select(_db.deviceKeys)
          ..where((k) => k.name.equals(_keyName)))
        .getSingleOrNull();
    try {
      if (row != null) {
        try {
          final key = await _unwrap(base64Decode(row.wrapped));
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
