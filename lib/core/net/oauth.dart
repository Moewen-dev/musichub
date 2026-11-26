import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../log/app_logger.dart';

class OAuthException implements Exception {
  OAuthException(this.message, {this.code});
  final String message;
  final String? code;

  @override
  String toString() => 'OAuthException(${code ?? '-'}): $message';
}

/// Konfiguration eines OAuth-2-Anbieters (Authorization Code + PKCE).
class OAuthConfig {
  const OAuthConfig({
    required this.authorizeEndpoint,
    required this.tokenEndpoint,
    required this.clientId,
    required this.redirectUri,
    required this.scopes,
    this.extraAuthorizeParams = const {},
  });

  final Uri authorizeEndpoint;
  final Uri tokenEndpoint;
  final String clientId;

  /// Muss `http://127.0.0.1:<port>/<pfad>` sein (Loopback, Desktop).
  final Uri redirectUri;
  final List<String> scopes;
  final Map<String, String> extraAuthorizeParams;
}

/// Ein Satz Tokens, wie ihn der Token-Endpunkt liefert.
class TokenSet {
  const TokenSet({
    required this.accessToken,
    required this.expiresAt,
    this.refreshToken,
    this.scope,
  });

  factory TokenSet.fromTokenResponse(
    Map<String, Object?> json, {
    required DateTime now,
    String? previousRefreshToken,
  }) {
    final access = json['access_token'];
    if (access is! String || access.isEmpty) {
      throw OAuthException('Antwort enthält kein access_token');
    }
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    return TokenSet(
      accessToken: access,
      // Manche Anbieter (z. B. Spotify) schicken beim Refresh kein neues
      // Refresh-Token mit – dann gilt das alte weiter.
      refreshToken: (json['refresh_token'] as String?) ?? previousRefreshToken,
      expiresAt: now.add(Duration(seconds: expiresIn)),
      scope: json['scope'] as String?,
    );
  }

  factory TokenSet.fromJson(Map<String, Object?> json) => TokenSet(
        accessToken: json['access_token']! as String,
        refreshToken: json['refresh_token'] as String?,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(json['expires_at']! as int, isUtc: true),
        scope: json['scope'] as String?,
      );

  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;
  final String? scope;

  /// Gilt als abgelaufen, wenn weniger als [leeway] Restlaufzeit bleibt.
  bool isExpired(DateTime now, {Duration leeway = const Duration(seconds: 60)}) =>
      !now.add(leeway).isBefore(expiresAt);

  Map<String, Object?> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt.toUtc().millisecondsSinceEpoch,
        'scope': scope,
      };
}

/// PKCE-Paar (RFC 7636, Methode S256).
class Pkce {
  Pkce._(this.verifier, this.challenge);

  factory Pkce.generate([Random? random]) {
    final rnd = random ?? Random.secure();
    final verifier = List.generate(64, (_) => _unreserved[rnd.nextInt(_unreserved.length)]).join();
    return Pkce._(verifier, challengeFor(verifier));
  }

  static const _unreserved =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

  static String challengeFor(String verifier) =>
      base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');

  final String verifier;
  final String challenge;
}

/// Führt die Anmeldung per Browser durch und tauscht/erneuert Tokens.
class OAuthPkceClient {
  OAuthPkceClient(
    this.config, {
    HttpClient? httpClient,
    AppLogger? logger,
    DateTime Function()? now,
    Random? random,
  })  : _http = httpClient ?? HttpClient(),
        _logger = logger ?? AppLogger.silent,
        _now = now ?? DateTime.now,
        _random = random ?? Random.secure();

  final OAuthConfig config;
  final HttpClient _http;
  final AppLogger _logger;
  final DateTime Function() _now;
  final Random _random;

  /// Öffnet über [openBrowser] die Anmeldeseite, wartet auf den Rücksprung
  /// an den lokalen Loopback-Server und tauscht den Code gegen Tokens.
  Future<TokenSet> authorize({
    required Future<void> Function(Uri url) openBrowser,
    Duration timeout = const Duration(minutes: 5),
    Future<void>? cancel,
  }) async {
    final redirect = config.redirectUri;
    if (redirect.scheme != 'http' || redirect.host != '127.0.0.1' || !redirect.hasPort) {
      throw ArgumentError('redirectUri muss http://127.0.0.1:<port>/... sein');
    }

    final pkce = Pkce.generate(_random);
    final state = Pkce.generate(_random).verifier.substring(0, 32);
    final url = config.authorizeEndpoint.replace(queryParameters: {
      ...config.authorizeEndpoint.queryParameters,
      'response_type': 'code',
      'client_id': config.clientId,
      'redirect_uri': redirect.toString(),
      'scope': config.scopes.join(' '),
      'state': state,
      'code_challenge_method': 'S256',
      'code_challenge': pkce.challenge,
      ...config.extraAuthorizeParams,
    });

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, redirect.port);
    try {
      final code = Completer<String>();
      server.listen((request) async {
        if (request.uri.path != redirect.path) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        final params = request.uri.queryParameters;
        String? error;
        if (params['state'] != state) {
          error = 'Ungültiger state-Parameter';
        } else if (params['error'] != null) {
          error = params['error_description'] ?? params['error'];
        } else if ((params['code'] ?? '').isEmpty) {
          error = 'Kein Code erhalten';
        }
        request.response.headers.contentType = ContentType.html;
        request.response.write(_resultPage(error));
        await request.response.close();
        if (code.isCompleted) return;
        if (error != null) {
          code.completeError(OAuthException(error, code: params['error']));
        } else {
          code.complete(params['code']!);
        }
      });

      cancel?.then((_) {
        if (!code.isCompleted) code.completeError(OAuthException('Anmeldung abgebrochen', code: 'cancelled'));
      });

      // Ergebnis schon vor dem Öffnen des Browsers abfangen: Der Rücksprung
      // kann eintreffen, während openBrowser noch läuft.
      final pending = code.future
          .timeout(
            timeout,
            onTimeout: () => throw OAuthException('Zeitüberschreitung bei der Anmeldung'),
          )
          .then<Object>((c) => c, onError: (Object e) => e);

      _logger.info('oauth', 'Anmeldung gestartet: ${config.authorizeEndpoint.host}');
      await openBrowser(url);
      final result = await pending;
      if (result is! String) throw result;
      final authCode = result;
      final tokens = await _tokenRequest({
        'grant_type': 'authorization_code',
        'code': authCode,
        'redirect_uri': redirect.toString(),
        'code_verifier': pkce.verifier,
      });
      _logger.info('oauth', 'Anmeldung erfolgreich: ${config.authorizeEndpoint.host}');
      return tokens;
    } finally {
      await server.close(force: true);
    }
  }

  Future<TokenSet> refresh(TokenSet current) async {
    final refreshToken = current.refreshToken;
    if (refreshToken == null) {
      throw OAuthException('Kein Refresh-Token vorhanden – bitte neu anmelden');
    }
    return _tokenRequest(
      {'grant_type': 'refresh_token', 'refresh_token': refreshToken},
      previousRefreshToken: refreshToken,
    );
  }

  Future<TokenSet> _tokenRequest(Map<String, String> form, {String? previousRefreshToken}) async {
    final request = await _http.postUrl(config.tokenEndpoint);
    request.headers.contentType =
        ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.write(Uri(queryParameters: {...form, 'client_id': config.clientId}).query);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();

    Map<String, Object?> json;
    try {
      json = (jsonDecode(body) as Map).cast<String, Object?>();
    } on FormatException {
      throw OAuthException('Ungültige Antwort (HTTP ${response.statusCode})');
    }
    if (response.statusCode != 200) {
      throw OAuthException(
        (json['error_description'] ?? json['error'] ?? 'HTTP ${response.statusCode}').toString(),
        code: json['error'] as String?,
      );
    }
    return TokenSet.fromTokenResponse(json, now: _now(), previousRefreshToken: previousRefreshToken);
  }

  static String _resultPage(String? error) {
    final title = error == null ? 'Anmeldung erfolgreich' : 'Anmeldung fehlgeschlagen';
    final text = error == null
        ? 'Du kannst dieses Fenster schließen und zu MusicHub zurückkehren.'
        : const HtmlEscape().convert(error);
    return '<!doctype html><html lang="de"><meta charset="utf-8">'
        '<title>$title</title>'
        '<body style="font-family:sans-serif;background:#111;color:#eee;'
        'display:grid;place-items:center;height:100vh;margin:0">'
        '<div style="text-align:center"><h1>$title</h1><p>$text</p></div></body></html>';
  }

  void close() => _http.close(force: true);
}
