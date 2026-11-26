import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../log/app_logger.dart';

/// Liefert ein gültiges Access-Token. Mit [forceRefresh] muss ein neues
/// geholt werden (z. B. nach HTTP 401).
typedef TokenProvider = Future<String> Function({bool forceRefresh});

class ApiException implements Exception {
  ApiException(this.method, this.uri, this.statusCode, this.body);
  final String method;
  final Uri uri;
  final int statusCode;
  final String body;

  @override
  String toString() =>
      'ApiException: $method ${uri.replace(query: '')} → HTTP $statusCode ${AppLogger.mask(body)}';
}

/// Antwort einer API-Anfrage.
class ApiResponse {
  ApiResponse(this.statusCode, this.headers, this.body);
  final int statusCode;
  final HttpHeaders headers;
  final String body;

  /// Body als JSON (oder `null` bei leerem Body).
  Object? get json => body.isEmpty ? null : jsonDecode(body);
}

/// Schlanker JSON-Client auf Basis von `dart:io`.
///
/// - Bearer-Token mit automatischem Refresh bei HTTP 401 (einmal pro Anfrage)
/// - HTTP 429: wartet `Retry-After` Sekunden und versucht es erneut
/// - HTTP 5xx, Netzwerkfehler, Timeouts: exponentielles Backoff
/// - alle anderen Fehler: [ApiException]
class ApiClient {
  ApiClient({
    required this.baseUri,
    this.tokenProvider,
    HttpClient? httpClient,
    this.maxRetries = 4,
    this.timeout = const Duration(seconds: 30),
    this.maxRetryAfter = const Duration(minutes: 2),
    AppLogger? logger,
    Future<void> Function(Duration)? sleep,
    Random? random,
    this.tag = 'api',
    this.defaultHeaders = const {},
  })  : _http = httpClient ?? HttpClient(),
        _logger = logger ?? AppLogger.silent,
        _sleep = sleep ?? Future.delayed,
        _random = random ?? Random();

  final Uri baseUri;
  final TokenProvider? tokenProvider;
  final int maxRetries;
  final Duration timeout;
  final Duration maxRetryAfter;
  final String tag;

  /// Wird bei jeder Anfrage gesetzt (z. B. JSON:API-`Accept`-Header).
  final Map<String, String> defaultHeaders;
  final HttpClient _http;
  final AppLogger _logger;
  final Future<void> Function(Duration) _sleep;
  final Random _random;

  /// Löst [pathOrUrl] relativ zur [baseUri] auf. Absolute URLs (z. B. `next`
  /// bei Paginierung) werden unverändert übernommen.
  ///
  /// Werte in [query] sind `String` oder `Iterable<String>` (Liste →
  /// wiederholter Parameter, z. B. `filter[id]=1&filter[id]=2`).
  Uri resolve(String pathOrUrl, [Map<String, Object>? query]) {
    final uri = pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')
        ? Uri.parse(pathOrUrl)
        : baseUri.resolve(pathOrUrl);
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: <String, Object>{...uri.queryParametersAll, ...query});
  }

  Future<Object?> getJson(String pathOrUrl, {Map<String, Object>? query}) async =>
      (await send('GET', pathOrUrl, query: query)).json;

  Future<Object?> postJson(String pathOrUrl, Object? body, {Map<String, Object>? query}) async =>
      (await send('POST', pathOrUrl, jsonBody: body, query: query)).json;

  Future<Object?> putJson(String pathOrUrl, Object? body, {Map<String, Object>? query}) async =>
      (await send('PUT', pathOrUrl, jsonBody: body, query: query)).json;

  Future<Object?> deleteJson(String pathOrUrl, {Object? body, Map<String, Object>? query}) async =>
      (await send('DELETE', pathOrUrl, jsonBody: body, query: query)).json;

  Future<ApiResponse> send(
    String method,
    String pathOrUrl, {
    Map<String, Object>? query,
    Object? jsonBody,
    Map<String, String> headers = const {},
  }) async {
    final uri = resolve(pathOrUrl, query);
    var attempt = 0;
    var refreshed = false;

    while (true) {
      attempt++;
      final String? token =
          tokenProvider == null ? null : await tokenProvider!(forceRefresh: false);
      ApiResponse response;
      try {
        response = await _once(method, uri, token, jsonBody, headers);
      } on Object catch (e) {
        if (!_isTransient(e) || attempt > maxRetries) rethrow;
        final wait = _backoff(attempt);
        _logger.warning(tag, '$method ${uri.path}: $e – neuer Versuch in ${wait.inMilliseconds} ms');
        await _sleep(wait);
        continue;
      }

      final status = response.statusCode;
      if (status >= 200 && status < 300) return response;

      if (status == 401 && tokenProvider != null && !refreshed) {
        refreshed = true;
        _logger.info(tag, '$method ${uri.path}: 401 – Token wird erneuert');
        await tokenProvider!(forceRefresh: true);
        continue;
      }

      if ((status == 429 || status >= 500) && attempt <= maxRetries) {
        final wait = status == 429 ? _retryAfter(response) : _backoff(attempt);
        _logger.warning(tag, '$method ${uri.path}: HTTP $status – warte ${wait.inMilliseconds} ms');
        await _sleep(wait);
        continue;
      }

      throw ApiException(method, uri, status, response.body);
    }
  }

  Future<ApiResponse> _once(
    String method,
    Uri uri,
    String? token,
    Object? jsonBody,
    Map<String, String> headers,
  ) async {
    final request = await _http.openUrl(method, uri).timeout(timeout);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (token != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    defaultHeaders.forEach(request.headers.set);
    headers.forEach(request.headers.set);
    if (jsonBody != null) {
      final bytes = utf8.encode(jsonEncode(jsonBody));
      request.headers.contentType ??= ContentType('application', 'json', charset: 'utf-8');
      request.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close().timeout(timeout);
    final body = await response.transform(utf8.decoder).join().timeout(timeout);
    _logger.debug(tag, '$method ${uri.path} → ${response.statusCode}');
    return ApiResponse(response.statusCode, response.headers, body);
  }

  bool _isTransient(Object e) =>
      e is SocketException || e is TimeoutException || e is HttpException;

  Duration _backoff(int attempt) {
    final base = 500 * pow(2, attempt - 1).toInt();
    final jitter = _random.nextInt(250);
    return Duration(milliseconds: min(base + jitter, 30000));
  }

  Duration _retryAfter(ApiResponse response) {
    final header = response.headers.value('retry-after');
    final seconds = int.tryParse(header ?? '') ?? 1;
    final wait = Duration(seconds: max(seconds, 1));
    return wait > maxRetryAfter ? maxRetryAfter : wait;
  }

  void close() => _http.close(force: true);
}
