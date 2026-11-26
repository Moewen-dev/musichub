import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/net/oauth.dart';
import 'package:musichub/core/net/token_manager.dart';
import 'package:musichub/core/secrets/secret_store.dart';

/// Simuliert den Token-Endpunkt eines Anbieters.
class FakeTokenServer {
  FakeTokenServer._(this._server);

  static Future<FakeTokenServer> start() async =>
      FakeTokenServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0)).._listen();

  final HttpServer _server;
  final forms = <Map<String, String>>[];
  (int, Map<String, Object?>) Function(Map<String, String> form) respond =
      (form) => (200, {'access_token': 'A1', 'refresh_token': 'R1', 'expires_in': 3600});

  Uri get tokenEndpoint => Uri.parse('http://127.0.0.1:${_server.port}/token');

  void _listen() {
    _server.listen((req) async {
      final form = Uri.splitQueryString(await utf8.decoder.bind(req).join());
      forms.add(form);
      final (status, json) = respond(form);
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(json));
      await req.response.close();
    });
  }

  Future<void> close() => _server.close(force: true);
}

Future<int> freePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

/// „Browser“, der direkt zum Redirect zurückspringt.
Future<void> Function(Uri) browserReturning(Map<String, String> Function(Uri authUrl) params) {
  return (Uri url) async {
    final redirect = Uri.parse(url.queryParameters['redirect_uri']!);
    final client = HttpClient();
    try {
      final req = await client.getUrl(redirect.replace(queryParameters: params(url)));
      final res = await req.close();
      await res.drain<void>();
    } finally {
      client.close();
    }
  };
}

void main() {
  test('PKCE-Challenge entspricht dem RFC-7636-Beispiel', () {
    // Offizielles Beispiel aus RFC 7636, Anhang B:
    expect(
      Pkce.challengeFor('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
    final p = Pkce.generate();
    expect(p.verifier, hasLength(64));
    expect(p.challenge, isNot(contains('=')));
  });

  group('OAuthPkceClient', () {
    late FakeTokenServer tokenServer;
    late OAuthConfig config;

    setUp(() async {
      tokenServer = await FakeTokenServer.start();
      final port = await freePort();
      config = OAuthConfig(
        authorizeEndpoint: Uri.parse('https://login.example.com/authorize'),
        tokenEndpoint: tokenServer.tokenEndpoint,
        clientId: 'client-123',
        redirectUri: Uri.parse('http://127.0.0.1:$port/callback'),
        scopes: ['playlists.read', 'playlists.write'],
      );
    });
    tearDown(() => tokenServer.close());

    test('kompletter Ablauf: Browser → Callback → Token', () async {
      Uri? authUrl;
      final client = OAuthPkceClient(config, now: () => DateTime.utc(2026, 11, 21, 12));
      final tokens = await client.authorize(
        openBrowser: browserReturning((url) {
          authUrl = url;
          return {'code': 'CODE-1', 'state': url.queryParameters['state']!};
        }),
      );

      final q = authUrl!.queryParameters;
      expect(q['response_type'], 'code');
      expect(q['client_id'], 'client-123');
      expect(q['scope'], 'playlists.read playlists.write');
      expect(q['code_challenge_method'], 'S256');

      final form = tokenServer.forms.single;
      expect(form['grant_type'], 'authorization_code');
      expect(form['code'], 'CODE-1');
      expect(form['client_id'], 'client-123');
      expect(Pkce.challengeFor(form['code_verifier']!), q['code_challenge']);

      expect(tokens.accessToken, 'A1');
      expect(tokens.refreshToken, 'R1');
      expect(tokens.expiresAt, DateTime.utc(2026, 11, 21, 13));
    });

    test('falscher state wird abgelehnt', () async {
      final client = OAuthPkceClient(config);
      await expectLater(
        client.authorize(openBrowser: browserReturning((_) => {'code': 'x', 'state': 'gefälscht'})),
        throwsA(isA<OAuthException>()),
      );
      expect(tokenServer.forms, isEmpty);
    });

    test('Abbruch durch Nutzer (error=access_denied)', () async {
      final client = OAuthPkceClient(config);
      await expectLater(
        client.authorize(
          openBrowser: browserReturning(
            (url) => {'error': 'access_denied', 'state': url.queryParameters['state']!},
          ),
        ),
        throwsA(isA<OAuthException>().having((e) => e.code, 'code', 'access_denied')),
      );
    });

    test('Abbrechen in der App beendet das Warten und gibt den Port frei', () async {
      final cancel = Completer<void>();
      final client = OAuthPkceClient(config);
      final result = client.authorize(openBrowser: (_) async => cancel.complete(), cancel: cancel.future);
      await expectLater(result, throwsA(isA<OAuthException>().having((e) => e.code, 'code', 'cancelled')));
      // Zweiter Versuch kann den Port wieder belegen.
      final again = Completer<void>();
      await expectLater(
        client.authorize(openBrowser: (_) async => again.complete(), cancel: again.future),
        throwsA(isA<OAuthException>()),
      );
    });

    test('Refresh behält altes Refresh-Token, wenn keins zurückkommt', () async {
      tokenServer.respond = (form) => (200, {'access_token': 'A2', 'expires_in': 3600});
      final client = OAuthPkceClient(config);
      final next = await client.refresh(
        TokenSet(accessToken: 'A1', refreshToken: 'R1', expiresAt: DateTime.utc(2000)),
      );
      expect(tokenServer.forms.single['grant_type'], 'refresh_token');
      expect(tokenServer.forms.single['refresh_token'], 'R1');
      expect(next.accessToken, 'A2');
      expect(next.refreshToken, 'R1');
    });

    test('nur Loopback-Redirects sind erlaubt', () async {
      final bad = OAuthConfig(
        authorizeEndpoint: config.authorizeEndpoint,
        tokenEndpoint: config.tokenEndpoint,
        clientId: 'c',
        redirectUri: Uri.parse('http://localhost:8080/callback'),
        scopes: const [],
      );
      await expectLater(
        OAuthPkceClient(bad).authorize(openBrowser: (_) async {}),
        throwsArgumentError,
      );
    });
  });

  group('TokenManager', () {
    late FakeTokenServer tokenServer;
    late MemorySecretStore store;
    late DateTime now;
    late TokenManager manager;

    setUp(() async {
      tokenServer = await FakeTokenServer.start();
      store = MemorySecretStore();
      now = DateTime.utc(2026, 11, 21, 12);
      final oauth = OAuthPkceClient(
        OAuthConfig(
          authorizeEndpoint: Uri.parse('https://login.example.com/authorize'),
          tokenEndpoint: tokenServer.tokenEndpoint,
          clientId: 'c',
          redirectUri: Uri.parse('http://127.0.0.1:${await freePort()}/callback'),
          scopes: const [],
        ),
        now: () => now,
      );
      manager = TokenManager(service: 'tidal', store: store, oauth: oauth, now: () => now);
      await store.write(
        'oauth.tidal',
        jsonEncode(TokenSet(
          accessToken: 'A1',
          refreshToken: 'R1',
          expiresAt: now.add(const Duration(hours: 1)),
        ).toJson()),
      );
    });
    tearDown(() => tokenServer.close());

    test('liefert gültiges Token ohne Refresh', () async {
      expect(await manager.accessToken(), 'A1');
      expect(tokenServer.forms, isEmpty);
    });

    test('erneuert abgelaufenes Token und speichert es', () async {
      tokenServer.respond = (_) => (200, {'access_token': 'A2', 'refresh_token': 'R2', 'expires_in': 3600});
      now = now.add(const Duration(minutes: 59, seconds: 30)); // < 60 s Restlaufzeit
      expect(await manager.accessToken(), 'A2');
      expect(jsonDecode((await store.read('oauth.tidal'))!)['refresh_token'], 'R2');
    });

    test('gleichzeitige Anfragen lösen nur einen Refresh aus', () async {
      tokenServer.respond = (_) => (200, {'access_token': 'A2', 'expires_in': 3600});
      final results = await Future.wait([
        for (var i = 0; i < 5; i++) manager.accessToken(forceRefresh: true),
      ]);
      expect(results.toSet(), {'A2'});
      expect(tokenServer.forms, hasLength(1));
    });

    test('invalid_grant trennt die Verbindung', () async {
      tokenServer.respond = (_) => (400, {'error': 'invalid_grant'});
      await expectLater(manager.accessToken(forceRefresh: true), throwsA(isA<OAuthException>()));
      expect(await manager.isConnected, isFalse);
    });

    test('ohne Anmeldung: verständlicher Fehler', () async {
      await manager.disconnect();
      await expectLater(
        manager.accessToken(),
        throwsA(isA<OAuthException>().having((e) => e.code, 'code', 'not_connected')),
      );
    });
  });
}
