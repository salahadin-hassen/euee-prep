import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/network/network_client.dart';

void main() {
  late HttpServer server;
  late Directory tempDir;
  late IoNetworkClient client;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    tempDir = await Directory.systemTemp.createTemp('network_client_test');
    client = IoNetworkClient(connectionTimeout: const Duration(seconds: 5));
  });

  tearDown(() async {
    await server.close(force: true);
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {
      // Temp cleanup is best-effort.
    }
  });

  Uri uri(String path) =>
      Uri.parse('http://${server.address.address}:${server.port}$path');

  group('send', () {
    test('returns status and body for any status, with headers and JSON', () async {
      server.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        request.response.statusCode = 403;
        request.response.write(jsonEncode({
          'method': request.method,
          'auth': request.headers.value('authorization'),
          'got': jsonDecode(body),
        }));
        await request.response.close();
      });
      final result = await client.send('POST', uri('/api/purchases'),
          headers: const {'Authorization': 'Bearer t'}, jsonBody: {'k': 1});
      expect(result.statusCode, 403);
      expect(result.isSuccess, isFalse);
      expect(result.json, {'method': 'POST', 'auth': 'Bearer t', 'got': {'k': 1}});
    });
  });

  group('a file host that does not deliver', () {
    late HttpServer fast;
    late HttpServer original;
    late List<String?> asked;
    final file = List.filled(5000, 7);

    /// The server sends the phone to [fast], and to [original] when asked to.
    setUp(() async {
      client = IoNetworkClient(
        connectionTimeout: const Duration(seconds: 5),
        stallTimeout: const Duration(seconds: 5),
        fileHostTimeout: const Duration(milliseconds: 200),
      );
      fast = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      original = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      asked = [];
      final (fastPort, originalPort) = (fast.port, original.port);
      server.listen((request) async {
        final source = request.headers.value('x-download-source');
        asked.add(source);
        final port = source == 'backup' ? originalPort : fastPort;
        expect(request.headers.value('authorization'), 'Bearer t');
        await request.response
            .redirect(Uri.parse('http://127.0.0.1:$port/file'));
      });
      original.listen((request) async {
        expect(request.headers.value('authorization'), isNull);
        request.response.contentLength = file.length;
        request.response.add(file);
        await request.response.close();
      });
    });
    tearDown(() async {
      await fast.close(force: true);
      await original.close(force: true);
    });

    Future<List<int>> download(List<int> progress) async {
      final to = File('${tempDir.path}/f.zip');
      await client.downloadToFile(uri('/d'),
          destination: to,
          headers: const {'Authorization': 'Bearer t'},
          onProgress: (received, _) => progress.add(received));
      return to.readAsBytes();
    }

    final failures = <String, void Function(HttpRequest)>{
      'answers with an error': (r) {
        r.response.statusCode = 503;
        r.response.close();
      },
      'never answers': (_) {},
      'stops half way': (r) async {
        r.response.contentLength = file.length;
        r.response.add(file.sublist(0, 3000));
        await r.response.flush();
      },
      'cuts the connection half way': (r) async {
        r.response.contentLength = file.length;
        r.response.add(file.sublist(0, 3000));
        await r.response.flush();
        await fast.close(force: true);
      },
    };
    for (final MapEntry(key: name, value: answer) in failures.entries) {
      test('$name: the original arrives whole and nobody notices', () async {
        fast.listen(answer);
        final progress = <int>[];
        final watch = Stopwatch()..start();
        expect(await download(progress), file);
        expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
        expect(asked, [null, 'backup']);
        expect(progress, [...progress]..sort(), reason: 'never backwards');
        expect(progress.last, file.length);
      });
    }

    test('a closed host is replaced too', () async {
      await fast.close(force: true);
      expect(await download([]), file);
    });

    test('a host that works is asked once', () async {
      fast.listen((r) {
        r.response.add(file);
        r.response.close();
      });
      expect(await download([]), file);
      expect(asked, [null]);
    });

    test('when both fail the student is told, after one retry', () async {
      await fast.close(force: true);
      await original.close(force: true);
      await expectLater(download([]), throwsA(isA<NetworkRequestException>()));
      expect(asked, [null, 'backup']);
    });
  });

  test('a connection that hangs is replaced by a new one, and sent once',
      () async {
    // Speaks HTTP only from the second connection on; the first hangs in its
    // TLS handshake, as a bad route does.
    final raw = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(raw.close);
    var connections = 0;
    final secure = <Socket>[];
    raw.listen((s) {
      connections++;
      secure.add(s);
      if (connections > 1) s.destroy();
    });
    client = IoNetworkClient(
      connectionTimeout: const Duration(seconds: 5),
      firstConnectTimeout: const Duration(milliseconds: 200),
    );
    final watch = Stopwatch()..start();
    await expectLater(
      client.send('POST', Uri.parse('https://127.0.0.1:${raw.port}/x')),
      throwsA(isA<NetworkRequestException>()),
    );
    expect(connections, 2);
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
  });

  group('a connection that fails half way', () {
    setUp(() => client = IoNetworkClient(
          connectionTimeout: const Duration(seconds: 5),
          stallTimeout: const Duration(milliseconds: 200),
        ));

    test('a server that never answers ends in a network error', () async {
      server.listen((_) {});
      await expectLater(client.getString(uri('/x')),
          throwsA(isA<NetworkRequestException>()));
      await expectLater(client.send('GET', uri('/x')),
          throwsA(isA<NetworkRequestException>()));
    });

    test('a download that stops moving ends; a slow one that moves does not',
        () async {
      server.listen((request) async {
        final response = request.response..bufferOutput = false;
        final isStalled = request.uri.path == '/stalled';
        response.contentLength = 4;
        for (var i = 0; i < 4; i++) {
          if (isStalled && i == 2) return;
          response.add([i]);
          await response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 80));
        }
        await response.close();
      });
      final file = File('${tempDir.path}/a.zip');
      await expectLater(
          client.downloadToFile(uri('/stalled'), destination: file),
          throwsA(isA<NetworkRequestException>()));
      await client.downloadToFile(uri('/slow'), destination: file);
      expect(await file.readAsBytes(), [0, 1, 2, 3]);
    });

    test('a failed TLS handshake is a network error', () async {
      final plain = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(plain.close);
      plain.listen((socket) => socket
        ..write('this is not TLS')
        ..destroy());
      final https = Uri.parse('https://127.0.0.1:${plain.port}/x');
      await expectLater(client.getString(https),
          throwsA(isA<NetworkRequestException>()));
      await expectLater(client.send('GET', https),
          throwsA(isA<NetworkRequestException>()));
      await expectLater(
          client.downloadToFile(https,
              destination: File('${tempDir.path}/b.zip')),
          throwsA(isA<NetworkRequestException>()));
    });
  });

  group('getString', () {
    test('returns the response body', () async {
      server.listen((request) async {
        request.response.headers.contentType = ContentType.text;
        request.response.write('{"papers":[]}');
        await request.response.close();
      });

      final body = await client.getString(uri('/catalog'));

      expect(body, '{"papers":[]}');
    });

    test('throws HttpStatusException on non-200 responses', () async {
      server.listen((request) async {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });

      await expectLater(
        client.getString(uri('/missing')),
        throwsA(
          isA<HttpStatusException>()
              .having((e) => e.statusCode, 'statusCode', HttpStatus.notFound),
        ),
      );
    });

    test('throws NetworkRequestException when the connection is refused',
        () async {
      final deadPort = server.port;
      await server.close(force: true);

      await expectLater(
        client.getString(Uri.parse('http://127.0.0.1:$deadPort/catalog')),
        throwsA(isA<NetworkRequestException>()),
      );
    });
  });

  group('downloadToFile', () {
    test('streams the body to disk and reports progress', () async {
      final payload = List<int>.generate(100, (i) => i % 256);
      server.listen((request) async {
        request.response.headers.contentLength = payload.length;
        request.response.add(payload);
        await request.response.close();
      });

      final destination = File('${tempDir.path}${Platform.pathSeparator}pack.zip');
      final progress = <(int, int?)>[];
      await client.downloadToFile(
        uri('/pack.zip'),
        destination: destination,
        onProgress: (received, total) => progress.add((received, total)),
      );

      expect(await destination.readAsBytes(), payload);
      expect(progress, isNotEmpty);
      final received = progress.map((p) => p.$1).toList();
      final sorted = List<int>.from(received)..sort();
      expect(received, sorted, reason: 'progress must be monotonically increasing');
      expect(received.first, greaterThan(0));
      expect(progress.last.$1, payload.length);
      expect(progress.last.$2, payload.length);
    });

    // The controlled download endpoint answers 302 to a short signed URL.
    // Installed apps must follow it with no update.
    test('follows a redirect to the file and sends the given headers', () async {
      final payload = List<int>.generate(64, (i) => i);
      final seen = <String, String?>{};
      server.listen((request) async {
        if (request.uri.path == '/api/papers/p/1.0.0/download') {
          seen['install'] = request.headers.value('x-install-id');
          request.response.statusCode = HttpStatus.found;
          request.response.headers.set(HttpHeaders.locationHeader, uri('/storage/p.zip?token=t').toString());
        } else {
          seen['storagePath'] = request.uri.path;
          request.response.headers.contentLength = payload.length;
          request.response.add(payload);
        }
        await request.response.close();
      });

      final destination = File('${tempDir.path}${Platform.pathSeparator}redirected.zip');
      await client.downloadToFile(
        uri('/api/papers/p/1.0.0/download'),
        destination: destination,
        headers: const {'X-Install-Id': 'install-1234'},
      );

      expect(await destination.readAsBytes(), payload);
      expect(seen['install'], 'install-1234');
      expect(seen['storagePath'], '/storage/p.zip');
    });

    test('never forwards the sign-in token to the storage host it is redirected to', () async {
      final storage = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      String? storageAuth = 'not called';
      storage.listen((request) async {
        storageAuth = request.headers.value(HttpHeaders.authorizationHeader);
        request.response.add([1, 2, 3]);
        await request.response.close();
      });
      String? endpointAuth;
      server.listen((request) async {
        endpointAuth = request.headers.value(HttpHeaders.authorizationHeader);
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(HttpHeaders.locationHeader,
            'http://localhost:${storage.port}/object/p.zip?token=t');
        await request.response.close();
      });

      final destination = File('${tempDir.path}${Platform.pathSeparator}paid.zip');
      await client.downloadToFile(uri('/api/papers/p/1.0.0/download'),
          destination: destination,
          headers: const {'Authorization': 'Bearer secret-session-token'});
      await storage.close(force: true);

      expect(endpointAuth, 'Bearer secret-session-token');
      expect(storageAuth, isNull);
      expect(await destination.readAsBytes(), [1, 2, 3]);
    });

    test('stops after too many redirects', () async {
      server.listen((request) async {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(HttpHeaders.locationHeader, '/again');
        await request.response.close();
      });
      await expectLater(
        client.downloadToFile(uri('/loop'),
            destination: File('${tempDir.path}${Platform.pathSeparator}loop.zip')),
        throwsA(isA<HttpStatusException>()),
      );
    });

    test('surfaces 429 from the download endpoint as HttpStatusException', () async {
      server.listen((request) async {
        request.response.statusCode = HttpStatus.tooManyRequests;
        request.response.headers.set('Retry-After', '600');
        await request.response.close();
      });

      await expectLater(
        client.downloadToFile(uri('/api/papers/p/1.0.0/download'),
            destination: File('${tempDir.path}${Platform.pathSeparator}x.zip')),
        throwsA(isA<HttpStatusException>().having((e) => e.statusCode, 'statusCode', 429)),
      );
    });

    test('throws HttpStatusException on non-200 responses', () async {
      server.listen((request) async {
        request.response.statusCode = HttpStatus.forbidden;
        await request.response.close();
      });

      final destination = File('${tempDir.path}${Platform.pathSeparator}pack.zip');
      await expectLater(
        client.downloadToFile(uri('/pack.zip'), destination: destination),
        throwsA(
          isA<HttpStatusException>()
              .having((e) => e.statusCode, 'statusCode', HttpStatus.forbidden),
        ),
      );
      expect(await destination.exists(), isFalse);
    });

    test('throws NetworkRequestException when the connection is refused',
        () async {
      final deadPort = server.port;
      await server.close(force: true);

      final destination = File('${tempDir.path}${Platform.pathSeparator}pack.zip');
      await expectLater(
        client.downloadToFile(
          Uri.parse('http://127.0.0.1:$deadPort/pack.zip'),
          destination: destination,
        ),
        throwsA(isA<NetworkRequestException>()),
      );
    });

    test('propagates FileSystemException when the destination path is invalid',
        () async {
      final payload = utf8.encode('x' * 16);
      server.listen((request) async {
        request.response.headers.contentLength = payload.length;
        request.response.add(payload);
        await request.response.close();
      });

      // Point the destination at a path whose parent is an existing *file*,
      // which fails the directory creation/write with a FileSystemException.
      final blockingFile = File('${tempDir.path}${Platform.pathSeparator}blocker')
        ..writeAsStringSync('x');
      final destination =
          File('${blockingFile.path}${Platform.pathSeparator}pack.zip');

      await expectLater(
        client.downloadToFile(uri('/pack.zip'), destination: destination),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
