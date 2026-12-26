import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../network/network_client.dart';

/// Tells our server where the app broke, so it can be fixed.
///
/// A report is the error's type, up to six places in our own code, the app
/// version and "android": never the error's message, which can hold what is on
/// the screen. The server refuses anything else (content-studio/lib/app-errors.ts).
///
/// The app is mostly used offline, so reports wait in a small file and go out
/// the next time it starts with a connection.
class ErrorReporter {
  ErrorReporter({
    required NetworkClient network,
    required Future<File> Function() file,
    this.baseUrl = AppConfig.apiBaseUrl,
  })  : _network = network,
        _file = file;

  final NetworkClient _network;
  final Future<File> Function() _file;
  final String baseUrl;

  static const int maxWaiting = 10;

  /// Not our faults: no connection, or a server that said no.
  static const Set<String> _expected = {
    'NetworkRequestException',
    'HttpStatusException',
    'SocketException',
    'HandshakeException',
    'HttpException',
    'ClientException',
    'TimeoutException',
  };

  final Set<String> _seen = {};
  Future<void> _last = Future.value();

  /// Starts listening, and sends what is waiting from earlier.
  void install() {
    if (baseUrl.isEmpty) return;
    final flutter = FlutterError.onError;
    FlutterError.onError = (details) {
      flutter?.call(details);
      // An error while building a widget leaves a hole in the screen.
      report(details.exception, details.stack,
          fatal: details.library == 'widgets library');
    };
    final platform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack);
      return platform?.call(error, stack) ?? false;
    };
    _last = _last.then((_) => _send());
  }

  /// Saves one report. Each different error counts once per start.
  Future<void> report(Object error, StackTrace? stack, {bool fatal = false}) {
    final entry = describe(error, stack, fatal: fatal);
    if (entry == null || !_seen.add('${entry['kind']}${entry['frames']}')) {
      return _last;
    }
    return _last = _last.then((_) => _save(entry)).then((_) => _send());
  }

  @visibleForTesting
  static Map<String, Object>? describe(Object error, StackTrace? stack,
      {bool fatal = false}) {
    final kind = '${error.runtimeType}'.split('<').first;
    if (_expected.contains(kind) ||
        !RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,79}$').hasMatch(kind)) {
      return null;
    }
    final frames = RegExp(r'package:euee_prep/([A-Za-z0-9_/-]{1,80}\.dart:\d{1,6})')
        .allMatches('$stack')
        .map((m) => m.group(1)!)
        .take(6)
        .toList();
    return {
      'kind': kind,
      'frames': frames,
      'fatal': fatal,
      'app_version': AppConfig.currentAppVersion,
      'os': Platform.isIOS ? 'ios' : 'android',
    };
  }

  Future<List<Object?>> _waiting() async {
    try {
      return jsonDecode(await (await _file()).readAsString()) as List<Object?>;
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<Object?> list) async {
    try {
      final file = await _file();
      if (list.isEmpty) {
        if (await file.exists()) await file.delete();
      } else {
        await file.writeAsString(jsonEncode(list));
      }
    } catch (_) {
      // A report that can't be saved is lost. It must never cause an error.
    }
  }

  Future<void> _save(Map<String, Object> entry) async {
    final list = await _waiting();
    if (list.length < maxWaiting) await _write([...list, entry]);
  }

  Future<void> _send() async {
    final list = await _waiting();
    while (list.isNotEmpty) {
      final HttpResult result;
      try {
        result = await _network.send(
          'POST',
          Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}/api/app-errors'),
          jsonBody: list.first,
        );
      } catch (_) {
        return; // Offline: they wait.
      }
      if (result.statusCode == 429 || result.statusCode >= 500) return;
      list.removeAt(0); // Taken, or refused for good.
      await _write(list);
    }
  }
}
