import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Minimal HTTP abstraction for the app's backend calls.
///
/// The app deliberately has no third-party networking dependency: this wraps
/// `dart:io`'s [HttpClient] so catalog reads and ZIP downloads share one
/// seam — and so tests can script responses without touching the network.
abstract interface class NetworkClient {
  /// GETs [uri] and returns the response body as UTF-8 text.
  ///
  /// Throws [HttpStatusException] for non-200 responses and
  /// [NetworkRequestException] for connection-level failures.
  Future<String> getString(Uri uri);

  /// Sends a request and returns the status code and body, whatever the
  /// status. [jsonBody] is encoded as JSON. Throws [NetworkRequestException]
  /// only for connection-level failures.
  Future<HttpResult> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? jsonBody,
  });

  /// GETs [uri] and streams the response body into [destination].
  ///
  /// The body is never buffered in memory as a whole — chunks are written to
  /// disk as they arrive, which keeps peak memory flat on low-end devices.
  /// [onProgress] reports cumulative [receivedBytes] and the total size when
  /// the server provides a content length (otherwise `null`).
  /// [headers] are sent with the request; redirects are followed.
  Future<void> downloadToFile(
    Uri uri, {
    required File destination,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    Map<String, String> headers = const {},
  });
}

/// Status code and body of a [NetworkClient.send] call.
class HttpResult {
  const HttpResult(this.statusCode, this.body);

  final int statusCode;
  final String body;

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  /// The body as a JSON object, or an empty map when it is not one.
  Map<String, dynamic> get json {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }
}

/// Connection-level failure: DNS, TLS, socket reset, no route to host, or a
/// server that stopped answering.
class NetworkRequestException implements Exception {
  NetworkRequestException(this.uri, [this.cause]);

  final Uri uri;
  final Object? cause;

  @override
  String toString() => 'NetworkRequestException: GET $uri failed ($cause)';
}

/// The server answered with a non-200 status code.
class HttpStatusException implements Exception {
  HttpStatusException(this.uri, this.statusCode);

  final Uri uri;
  final int statusCode;

  @override
  String toString() => 'HttpStatusException: GET $uri returned $statusCode';
}

/// The device ran out of space while writing the response to disk (ENOSPC).
class InsufficientStorageException implements Exception {
  const InsufficientStorageException();

  @override
  String toString() => 'InsufficientStorageException: no space left on device';
}

/// The host the server sent a download to did not deliver the file.
class _FileHostException implements Exception {
  const _FileHostException();
}

/// POSIX `ENOSPC` — the errno reported when a write fails for lack of space.
const int _enospc = 28;

/// [NetworkClient] implementation backed by `dart:io`'s [HttpClient].
class IoNetworkClient implements NetworkClient {
  IoNetworkClient({
    this.connectionTimeout = const Duration(seconds: 30),
    this.stallTimeout = const Duration(seconds: 30),
    this.fileHostTimeout = const Duration(seconds: 10),
    this.firstConnectTimeout = const Duration(seconds: 6),
  });

  /// Timeout applied while establishing the connection.
  final Duration connectionTimeout;

  /// Longest silence allowed once connected: before the answer starts, and
  /// between two pieces of it. A slow download that keeps moving is never cut
  /// off; a connection the phone has silently lost is.
  final Duration stallTimeout;

  /// The same limits for the first file host a download is sent to, while
  /// there is still another one to ask for.
  final Duration fileHostTimeout;

  /// How long the first try to connect may take before a second one starts.
  final Duration firstConnectTimeout;

  @override
  Future<String> getString(Uri uri) async {
    final client = _newClient();
    try {
      final request = await _open(client, 'GET', uri);
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close().timeout(stallTimeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.timeout(stallTimeout).drain<void>();
        throw HttpStatusException(uri, response.statusCode);
      }
      return await response
          .timeout(stallTimeout)
          .transform(utf8.decoder).join();
    } on Exception catch (e) {
      if (_isConnectionFailure(e)) throw NetworkRequestException(uri, e);
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<HttpResult> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? jsonBody,
  }) async {
    final client = _newClient();
    try {
      final request = await _open(client, method, uri);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      headers.forEach(request.headers.set);
      if (jsonBody != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(jsonBody));
      }
      final response = await request.close().timeout(stallTimeout);
      final body = await response
          .timeout(stallTimeout)
          .transform(utf8.decoder).join();
      return HttpResult(response.statusCode, body);
    } on Exception catch (e) {
      if (_isConnectionFailure(e)) throw NetworkRequestException(uri, e);
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// Most redirects followed for one download.
  static const int maxRedirects = 5;

  /// Asks the download endpoint for the original instead of the fast copy.
  static const Map<String, String> _backupHeaders = {
    'X-Download-Source': 'backup',
  };

  @override
  Future<void> downloadToFile(
    Uri uri, {
    required File destination,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    Map<String, String> headers = const {},
  }) async {
    // Progress never runs backwards when the second try starts over.
    var shown = 0;
    void report(int received, int? total) {
      if (received <= shown) return;
      shown = received;
      onProgress?.call(received, total);
    }

    try {
      await _download(uri, destination, report, headers, hasBackup: true);
    } on _FileHostException {
      // The server answered and the file host did not deliver. The server can
      // name another one, so the student never sees this.
      await _download(
        uri,
        destination,
        report,
        {...headers, ..._backupHeaders},
        hasBackup: false,
      );
    }
  }

  Future<void> _download(
    Uri uri,
    File destination,
    void Function(int receivedBytes, int? totalBytes) onProgress,
    Map<String, String> headers, {
    required bool hasBackup,
  }) async {
    final client = _newClient();
    RandomAccessFile? handle;
    // Whether the server has sent us on to the host that holds the file.
    var atFileHost = false;
    // With another host to turn to, a silent one is given up on sooner.
    Duration patience(Duration usual) =>
        atFileHost && hasBackup && usual > fileHostTimeout
            ? fileHostTimeout
            : usual;
    try {
      // Redirects are followed here rather than by HttpClient, so [headers]
      // (which may carry a sign-in token) go only to the original origin and
      // never to the storage host the download endpoint redirects to.
      var current = uri;
      late HttpClientResponse response;
      for (var hop = 0;; hop++) {
        final request = await _open(client, 'GET', current)
            .timeout(patience(connectionTimeout + stallTimeout));
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        if (_sameOrigin(current, uri)) headers.forEach(request.headers.set);
        response = await request.close().timeout(patience(stallTimeout));
        if (!response.isRedirect) break;
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.timeout(stallTimeout).drain<void>();
        if (location == null || hop >= maxRedirects) {
          throw HttpStatusException(uri, response.statusCode);
        }
        current = current.resolve(location);
        atFileHost = !_sameOrigin(current, uri);
      }
      if (response.statusCode != HttpStatus.ok) {
        await response.timeout(patience(stallTimeout)).drain<void>();
        throw HttpStatusException(uri, response.statusCode);
      }

      final total = response.contentLength >= 0 ? response.contentLength : null;
      await destination.parent.create(recursive: true);
      handle = await destination.open(mode: FileMode.write);
      var received = 0;
      await for (final chunk in response.timeout(patience(stallTimeout))) {
        await handle.writeFrom(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      await handle.flush();
    } on FileSystemException catch (e) {
      if (e.osError?.errorCode == _enospc) {
        throw const InsufficientStorageException();
      }
      rethrow;
    } on Exception catch (e) {
      final isConnection = _isConnectionFailure(e);
      if (atFileHost && hasBackup && (isConnection || e is HttpStatusException)) {
        throw const _FileHostException();
      }
      if (isConnection) throw NetworkRequestException(uri, e);
      rethrow;
    } finally {
      if (handle != null) {
        try {
          await handle.close();
        } catch (_) {
          // Best effort — the file is being cleaned up by the caller anyway.
        }
      }
      client.close(force: true);
    }
  }

  /// Also bounds the TLS handshake, which [HttpClient.connectionTimeout] does
  /// not cover on every platform.
  ///
  /// Some connections hang for half a minute while the next one takes a
  /// moment, so the first try is short. Nothing has been sent at this point,
  /// so trying again is safe for every method.
  Future<HttpClientRequest> _open(
    HttpClient client,
    String method,
    Uri uri,
  ) async {
    final full = connectionTimeout + stallTimeout;
    if (firstConnectTimeout < full) {
      try {
        return await client.openUrl(method, uri).timeout(firstConnectTimeout);
      } on TimeoutException {
        // Fall through to a new connection with all the time it may need.
      }
    }
    return client.openUrl(method, uri).timeout(full);
  }

  static bool _isConnectionFailure(Exception e) =>
      e is SocketException ||
      e is HttpException ||
      e is TlsException ||
      e is TimeoutException;

  static bool _sameOrigin(Uri a, Uri b) =>
      a.scheme == b.scheme && a.host == b.host && a.port == b.port;

  HttpClient _newClient() {
    final client = HttpClient()..connectionTimeout = connectionTimeout;
    // Never transparently decompress: the byte count on disk must match the
    // catalog's size_bytes for progress reporting to be truthful.
    client.autoUncompress = false;
    return client;
  }
}
