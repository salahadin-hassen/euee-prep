import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// AES-256-GCM sealing of question content stored on the phone
/// (Decision 046, docs/content-protection-offline.md).
///
/// A sealed value is `enc1:` + base64(12-byte nonce ‖ ciphertext ‖ 16-byte tag).
/// The [context] (pack, question and field) is bound in as associated data,
/// so a sealed value cannot be moved to another question or field, and any
/// change to it is detected when it is opened.
class ContentCipher {
  ContentCipher(Uint8List key, {Random? random})
      : _key = Uint8List.fromList(key),
        _random = random ?? Random.secure() {
    if (key.length != 32) {
      throw ArgumentError('a content key is 32 bytes');
    }
  }

  static const String prefix = 'enc1:';
  static const int _nonceLength = 12;

  final Uint8List _key;
  final Random _random;

  static bool isSealed(String? value) =>
      value != null && value.startsWith(prefix);

  String seal(String plain, String context) {
    final nonce = Uint8List.fromList(
      List<int>.generate(_nonceLength, (_) => _random.nextInt(256)),
    );
    final sealed = _gcm(true, nonce, context)
        .process(Uint8List.fromList(utf8.encode(plain)));
    return prefix + base64Encode(Uint8List.fromList([...nonce, ...sealed]));
  }

  /// Throws [ContentSealException] when the value was changed, belongs to
  /// another context, or was sealed with another key.
  String open(String sealed, String context) {
    if (!isSealed(sealed)) throw const ContentSealException('not sealed');
    final Uint8List bytes;
    try {
      bytes = base64Decode(sealed.substring(prefix.length));
    } on FormatException {
      throw const ContentSealException('not valid base64');
    }
    if (bytes.length < _nonceLength + 16) {
      throw const ContentSealException('too short');
    }
    try {
      final plain = _gcm(false, bytes.sublist(0, _nonceLength), context)
          .process(bytes.sublist(_nonceLength));
      return utf8.decode(plain);
    } on InvalidCipherTextException {
      throw const ContentSealException('integrity check failed');
    } on ArgumentError {
      throw const ContentSealException('integrity check failed');
    }
  }

  /// [seal], away from the thread that draws the screen. For long texts.
  Future<String> sealInBackground(String plain, String context) =>
      _seal(_key, plain, context);

  /// [open] and then [read], both away from the thread that draws the screen.
  /// [read] must be a static or top-level function.
  Future<T> openInBackground<T>(
    String sealed,
    String context,
    T Function(String plain) read,
  ) =>
      _open(_key, sealed, context, read);

  // Static, so that only the arguments are sent to the other isolate.
  static Future<String> _seal(Uint8List key, String plain, String context) =>
      Isolate.run(() => ContentCipher(key).seal(plain, context));

  static Future<T> _open<T>(
    Uint8List key,
    String sealed,
    String context,
    T Function(String plain) read,
  ) =>
      Isolate.run(() => read(ContentCipher(key).open(sealed, context)));

  GCMBlockCipher _gcm(bool encrypt, Uint8List nonce, String context) {
    return GCMBlockCipher(AESEngine())
      ..init(
        encrypt,
        AEADParameters(
          KeyParameter(_key),
          128,
          nonce,
          Uint8List.fromList(utf8.encode(context)),
        ),
      );
  }
}

class ContentSealException implements Exception {
  const ContentSealException(this.message);

  final String message;

  @override
  String toString() => 'ContentSealException: $message';
}
