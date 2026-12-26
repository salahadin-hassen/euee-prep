import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Time since the phone started, sleep included. Unlike the date and time it
/// cannot be changed, by the student or by the network, so a running exam is
/// timed with it.
///
/// Null where the platform has no such clock (tests, desktop).
typedef ElapsedClock = Future<Duration?> Function();

final elapsedClockProvider = Provider<ElapsedClock>((ref) => _androidElapsed);

const _channel = MethodChannel('com.sahelyon.eueeprep/clock');

Future<Duration?> _androidElapsed() async {
  if (!Platform.isAndroid) return null;
  try {
    final ms = await _channel.invokeMethod<int>('elapsedRealtime');
    return ms == null ? null : Duration(milliseconds: ms);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
