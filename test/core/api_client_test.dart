import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/net/api_client.dart';

/// Lokaler Testserver, der vorab festgelegte Antworten der Reihe nach liefert.
class FakeServer {
  FakeServer._(this._server);

  static Future<FakeServer> start() async =>
      FakeServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0)).._listen();

  final HttpServer _server;
  final responses = <(int, String, Map<String, String>)>[];
  final requests = <({String method, String path, String? auth, String body})>[];

  Uri get base => Uri.parse('http://127.0.0.1:${_server.port}/v1/');

  void _listen() {
    _server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      requests.add((
        method: req.method,
        path: req.uri.toString(),
        auth: req.headers.value(HttpHeaders.authorizationHeader),
        body: body,
      ));
      final (status, text, headers) =
          responses.isEmpty ? (500, 'keine Antwort vorbereitet', <String, String>{}) : responses.removeAt(0);
      req.response.statusCode = status;
      headers.forEach(req.response.headers.set);
      req.response.write(text);
      await req.response.close();
    });
  }

  Future<void> close() => _server.close(force: true);
}

void main() {
  late FakeServer server;
  late List<Duration> sleeps;

  setUp(() async {
    server = await FakeServer.start();
    sleeps = [];
  });
  tearDown(() => server.close());

  ApiClient client({TokenProvider? tokens}) => ApiClient(
        baseUri: server.base,
        tokenProvider: tokens,
        sleep: (d) async => sleeps.add(d),
      );

  test('GET mit Query und Bearer-Token', () async {
    server.responses.add((200, '{"ok": true}', {}));
    final api = client(tokens: ({bool forceRefresh = false}) async => 'tok');
    final json = await api.getJson('me/playlists', query: {'limit': '50'});
    expect(json, {'ok': true});
    expect(server.requests.single.path, '/v1/me/playlists?limit=50');
    expect(server.requests.single.auth, 'Bearer tok');
  });

  test('absolute URLs (Paginierung) werden direkt verwendet', () async {
    server.responses.add((200, '[]', {}));
    final api = client();
    await api.getJson('${server.base}me/tracks?offset=50');
    expect(server.requests.single.path, '/v1/me/tracks?offset=50');
  });

  test('POST sendet JSON', () async {
    server.responses.add((201, '{"id":"p1"}', {}));
    final json = await client().postJson('me/playlists', {'name': 'Test'});
    expect(json, {'id': 'p1'});
    expect(jsonDecode(server.requests.single.body), {'name': 'Test'});
  });

  test('429 wartet Retry-After und versucht erneut', () async {
    server.responses
      ..add((429, '', {'Retry-After': '3'}))
      ..add((200, '{}', {}));
    await client().getJson('x');
    expect(server.requests, hasLength(2));
    expect(sleeps, [const Duration(seconds: 3)]);
  });

  test('5xx wird mit Backoff wiederholt', () async {
    server.responses
      ..add((503, '', {}))
      ..add((502, '', {}))
      ..add((200, '{}', {}));
    await client().getJson('x');
    expect(server.requests, hasLength(3));
    expect(sleeps, hasLength(2));
    expect(sleeps[1], greaterThan(sleeps[0]));
  });

  test('gibt nach maxRetries auf', () async {
    for (var i = 0; i < 10; i++) {
      server.responses.add((500, 'kaputt', {}));
    }
    await expectLater(
      client().getJson('x'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
    );
    expect(server.requests, hasLength(5)); // 1 + 4 Wiederholungen
  });

  test('401 erneuert das Token genau einmal', () async {
    server.responses
      ..add((401, '', {}))
      ..add((200, '{}', {}));
    var token = 'alt';
    var refreshes = 0;
    final api = client(tokens: ({bool forceRefresh = false}) async {
      if (forceRefresh) {
        refreshes++;
        token = 'neu';
      }
      return token;
    });
    await api.getJson('x');
    expect(refreshes, 1);
    expect(server.requests.map((r) => r.auth), ['Bearer alt', 'Bearer neu']);
  });

  test('zweites 401 nach Refresh führt zum Fehler', () async {
    server.responses
      ..add((401, '', {}))
      ..add((401, '', {}));
    final api = client(tokens: ({bool forceRefresh = false}) async => 't');
    await expectLater(api.getJson('x'), throwsA(isA<ApiException>()));
  });

  test('4xx ohne Wiederholung, Token im Fehlertext maskiert', () async {
    server.responses.add((400, '{"error":"bad","access_token":"leak"}', {}));
    final error = await client().getJson('x').then<Object?>((_) => null, onError: (Object e) => e);
    expect(error, isA<ApiException>());
    expect(error.toString(), isNot(contains('leak')));
    expect(server.requests, hasLength(1));
  });

  test('Netzwerkfehler werden wiederholt', () async {
    final port = server.base.port;
    await server.close();
    final api = ApiClient(
      baseUri: Uri.parse('http://127.0.0.1:$port/'),
      maxRetries: 2,
      sleep: (d) async => sleeps.add(d),
    );
    await expectLater(api.getJson('x'), throwsA(isA<SocketException>()));
    expect(sleeps, hasLength(2));
  });
}
