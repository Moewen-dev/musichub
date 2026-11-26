import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/core/net/api_client.dart';
import 'package:musichub/core/sync/sync_remote.dart';
import 'package:musichub/services/tidal/tidal_api.dart';
import 'package:musichub/services/tidal/tidal_sync_remote.dart';

/// Nimmt Schreib-Anfragen entgegen und merkt sie sich.
class _Recorder {
  _Recorder(this.server) {
    server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      calls.add((req.method, req.uri.path.replaceFirst('/v2/', ''), req.headers.contentType?.mimeType, body.isEmpty ? null : jsonDecode(body)));
      req.response.headers.contentType = ContentType('application', 'vnd.api+json');
      if (req.method == 'POST' && req.uri.path.endsWith('/playlists')) {
        req.response.statusCode = 201;
        req.response.write(jsonEncode({'data': {'id': 'neu-1', 'type': 'playlists', 'attributes': {'name': 'x'}}}));
      } else if (req.method == 'GET' && req.uri.path.endsWith('users/me')) {
        req.response.write(jsonEncode({'data': {'id': 'u1', 'type': 'users', 'attributes': {'country': 'DE'}}}));
      } else if (req.method == 'GET') {
        req.response.write(jsonEncode({
          'data': [
            {'id': '11', 'type': 'tracks', 'meta': {'itemId': 'aaa', 'addedAt': '2024-01-01T00:00:00Z'}},
            {'id': '22', 'type': 'tracks', 'meta': {'itemId': 'bbb'}},
          ],
          'links': {},
        }));
      }
      await req.response.close();
    });
  }

  final HttpServer server;
  final calls = <(String, String, String?, Object?)>[];
}

void main() {
  late _Recorder rec;
  late TidalApi api;

  setUp(() async {
    rec = _Recorder(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    api = TidalApi(ApiClient(
      baseUri: Uri.parse('http://127.0.0.1:${rec.server.port}/v2/'),
      defaultHeaders: TidalConfig.headers,
      sleep: (_) async {},
    ));
  });
  tearDown(() => rec.server.close(force: true));

  test('Playlist anlegen: JSON:API-Body, nicht öffentlich', () async {
    expect(await api.createPlaylist('  Mein Mix  '), 'neu-1');
    final (method, path, type, body) = rec.calls.single;
    expect((method, path, type), ('POST', 'playlists', 'application/vnd.api+json'));
    expect(body, {
      'data': {
        'type': 'playlists',
        'attributes': {'name': 'Mein Mix', 'accessType': 'UNLISTED'},
      },
    });
  });

  test('Einträge lesen mit itemId, hinzufügen in 50er-Paketen', () async {
    final remote = TidalSyncRemote(api);
    final items = await remote.playlistItems('p1');
    expect(items.map((i) => '$i'), ['11#aaa', '22#bbb']);

    rec.calls.clear();
    await remote.addItems('p1', [for (var i = 0; i < 120; i++) '$i'], beforeItemId: 'bbb');
    expect(rec.calls.map((c) => (c.$1, c.$2)).toSet(), {('POST', 'playlists/p1/relationships/items')});
    final bodies = [for (final c in rec.calls) c.$4! as Map];
    expect(bodies.map((b) => (b['data'] as List).length), [50, 50, 20]);
    expect(bodies.first['meta'], {'onDuplicates': 'ADD', 'positionBefore': 'bbb'});
    expect((bodies.first['data'] as List).first, {'type': 'tracks', 'id': '0'});
  });

  test('ohne Anker kein positionBefore', () async {
    await api.addPlaylistItems('p1', ['1']);
    expect((rec.calls.single.$4! as Map)['meta'], {'onDuplicates': 'ADD'});
  });

  test('entfernen und verschieben über itemId', () async {
    final remote = TidalSyncRemote(api);
    await remote.removeItems('p1', const [RemoteItem('11', 'aaa')]);
    expect(rec.calls.single.$1, 'DELETE');
    expect(rec.calls.single.$4, {
      'data': [
        {'type': 'tracks', 'id': '11', 'meta': {'itemId': 'aaa'}},
      ],
    });

    rec.calls.clear();
    final many = [for (var i = 0; i < 25; i++) RemoteItem('$i', 'it$i')];
    await remote.moveItems('p1', many, beforeItemId: 'zzz');
    expect(rec.calls.map((c) => c.$1), ['PATCH', 'PATCH']);
    final first = rec.calls[0].$4! as Map, second = rec.calls[1].$4! as Map;
    expect((first['data'] as List).length, 20);
    expect(first['meta'], {'positionBefore': 'zzz'});
    expect(((first['data'] as List).first as Map)['id'], '5', reason: 'hinteres Paket zuerst');
    expect((second['data'] as List).length, 5);
    expect(second['meta'], {'positionBefore': 'it5'}, reason: 'vorderes Paket vor das hintere');
  });

  test('Favoriten mit addedAt', () async {
    await api.addFavoriteTracks([RemoteEntry('7', DateTime.utc(2015, 3, 1)), const RemoteEntry('8')]);
    final (method, path, _, body) = rec.calls.single;
    expect((method, path), ('POST', 'userCollectionTracks/me/relationships/items'));
    expect(body, {
      'data': [
        {'type': 'tracks', 'id': '7', 'meta': {'addedAt': '2015-03-01T00:00:00.000Z'}},
        {'type': 'tracks', 'id': '8'},
      ],
    });
  });
}
