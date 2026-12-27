import 'dart:io' show Platform;

import 'package:flutter/services.dart';

const _channel = MethodChannel('com.sahelyon.eueeprep/device');

/// The id Android gives this app on this phone. It survives a reinstall, not
/// a factory reset. Null where there is none (tests, desktop).
Future<String?> androidDeviceId() => _call<String>('id');

/// Opens the phone's share list with [text]; false when there is none.
Future<bool> shareText(String text) async =>
    await _call<bool>('share', text) ?? false;

/// Opens a chat with [username], or the channel of that name; false when nothing on the phone can.
Future<bool> openTelegram(String username) async =>
    await _call<bool>('openTelegram', username) ?? false;

Future<T?> _call<T>(String method, [Object? argument]) async {
  if (!Platform.isAndroid) return null;
  try {
    return await _channel.invokeMethod<T>(method, argument);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
