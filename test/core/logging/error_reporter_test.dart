import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/logging/error_reporter.dart';
import 'package:euee_prep/core/network/network_client.dart';

class _Network implements NetworkClient {
  bool online = true;
  int status = 200;
  final sent = <Map<String, Object?>>[];

  @override
  Future<HttpResult> send(String method, Uri uri,
      {Map<String, String> headers = const {}, Object? jsonBody}) async {
    if (!online) throw NetworkRequestException(uri);
    expect('$method $uri', 'POST https://app.test/api/app-errors');
    if (status == 200) sent.add((jsonBody! as Map).cast());
    return HttpResult(status, '{}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

final _stack = StackTrace.fromString('''
#0      List.[] (dart:core-patch/growable_array.dart:264:36)
#1      ExamScreen.build (package:euee_prep/features/exams/exam_screen.dart:214:9)
#2      StatelessElement.build (package:flutter/src/widgets/framework.dart:5781:49)
#3      main (package:euee_prep/main.dart:12:3)
''');

void main() {
  late Directory dir;
  late File file;
  late _Network network;
  ErrorReporter reporter() => ErrorReporter(
      network: network, file: () async => file, baseUrl: 'https://app.test/');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('errors');
    file = File('${dir.path}/waiting.json');
    network = _Network();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('sends the type and our own places, never the message', () async {
    await reporter()
        .report(StateError('Question 4: secret text'), _stack, fatal: true);
    expect(network.sent.single, {
      'kind': 'StateError',
      'frames': ['features/exams/exam_screen.dart:214', 'main.dart:12'],
      'fatal': true,
      'app_version': '1.0.0',
      'os': 'android',
    });
    expect(jsonEncode(network.sent), isNot(contains('secret')));
    expect(file.existsSync(), isFalse, reason: 'nothing is left waiting');
  });

  test('the same error is sent once per start', () async {
    final r = reporter();
    await r.report(StateError('a'), _stack);
    await r.report(StateError('b'), _stack);
    expect(network.sent, hasLength(1));
  });

  test('offline reports wait, then go out later', () async {
    network.online = false;
    await reporter().report(StateError('a'), _stack);
    expect(file.existsSync(), isTrue);
    network.online = true;
    await reporter().report(ArgumentError('b'), _stack);
    expect(network.sent.map((s) => s['kind']), ['StateError', 'ArgumentError']);
    expect(file.existsSync(), isFalse);
  });

  test('keeps at most ten, and drops what the server refuses', () async {
    network.online = false;
    final r = reporter();
    for (var i = 0; i < 15; i++) {
      await r.report(StateError('x'),
          StackTrace.fromString('package:euee_prep/a.dart:$i:1'));
    }
    expect(jsonDecode(file.readAsStringSync()), hasLength(10));
    network
      ..online = true
      ..status = 400;
    await r.report(ArgumentError('y'), _stack);
    expect(file.existsSync(), isFalse);
  });

  test('no connection is not an error of ours', () async {
    await reporter()
        .report(NetworkRequestException(Uri.parse('https://x')), _stack);
    expect(network.sent, isEmpty);
  });

  test('a broken waiting file harms nothing', () async {
    file.writeAsStringSync('{not json');
    await reporter().report(StateError('a'), _stack);
    expect(network.sent, hasLength(1));
  });
}
