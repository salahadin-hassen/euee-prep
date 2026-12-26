import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Wraps and unwraps a content key with a key that never leaves the phone's
/// secure hardware (Android Keystore). Without this phone's Keystore, a
/// wrapped key is useless.
abstract interface class KeyWrapper {
  Future<Uint8List> wrap(Uint8List key);

  /// Throws [KeyUnwrapException] when the wrapped key can never be opened
  /// again, e.g. the database was restored onto another phone, and
  /// [KeystoreUnavailableException] when trying again later may work.
  Future<Uint8List> unwrap(Uint8List wrapped);
}

/// The platform offers no Keystore (not Android, or Android older than 6), or
/// it is not answering right now.
class KeystoreUnavailableException implements Exception {
  const KeystoreUnavailableException();
}

class KeyUnwrapException implements Exception {
  const KeyUnwrapException();
}

/// Android Keystore through `MainActivity.kt`.
class AndroidKeystoreWrapper implements KeyWrapper {
  const AndroidKeystoreWrapper();

  static const _channel = MethodChannel('com.sahelyon.eueeprep/keystore');

  /// A Keystore that cannot create or use its key is treated as absent:
  /// content is then stored as it was before sealing existed, rather than the
  /// download failing.
  @override
  Future<Uint8List> wrap(Uint8List key) async {
    try {
      return await _call('wrap', key);
    } on PlatformException {
      throw const KeystoreUnavailableException();
    }
  }

  @override
  Future<Uint8List> unwrap(Uint8List wrapped) async {
    try {
      return await _call('unwrap', wrapped);
    } on PlatformException catch (e) {
      // Only MainActivity's 'lost' means the key is gone. The caller replaces a
      // lost key, which makes every downloaded paper unreadable, so any other
      // failure counts as a Keystore that is busy.
      if (e.code == 'lost') throw const KeyUnwrapException();
      throw const KeystoreUnavailableException();
    }
  }

  Future<Uint8List> _call(String method, Uint8List bytes) async {
    // The Keystore exists only on Android; elsewhere (tests, desktop) content
    // is stored as before.
    if (!Platform.isAndroid) throw const KeystoreUnavailableException();
    try {
      final result = await _channel.invokeMethod<Uint8List>(method, bytes);
      if (result == null) throw const KeystoreUnavailableException();
      return result;
    } on MissingPluginException {
      throw const KeystoreUnavailableException();
    } on PlatformException catch (e) {
      if (e.code == 'unavailable') throw const KeystoreUnavailableException();
      rethrow;
    } on KeystoreUnavailableException {
      rethrow;
    } catch (_) {
      // Anything else is the channel failing, not a lost key: never treat it
      // as a reason to replace the key.
      throw const KeystoreUnavailableException();
    }
  }
}
