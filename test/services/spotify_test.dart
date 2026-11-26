import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/jobs/job_queue.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/net/api_client.dart';
import 'package:musichub/services/spotify/spotify_api.dart';
import 'package:musichub/services/spotify/spotify_importer.dart';

Map<String, Object?> track(String id, String name, {String artist = 'Daft Punk', String? isrc}) => {
      'id': id,
      'name': name,
      'type': 'track',
      'duration_ms': 200000,
      'explicit': false,
      'external_ids': {'isrc': isrc ?? 'ISRC$id'},
      'artists': [
        {'id': 'ar-$artist', 'name': artist},
      ],
      'album': {
        'id': 'al-$artist',
        'name': 'Album von $artist',
        'release_date': '2001-03-12',
        'images': [
          {'url': 'https://img/1.jpg'},
        ],
        'artists': [
          {'id': 'ar-$artist', 'name': artist},
        ],
      },
    };

/// Simuliert die Spotify Web API mit festen Routen und Paginierung.
class FakeSpotify {
  FakeSpotify._(this._server);

  static Future<FakeSpotify> start() async =>
      FakeSpotify._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0)).._listen();

  final HttpServer _server;
  final routes = <String, Object? Function(Uri uri)>{};
  final requested = <String>[];

  Uri get base => Uri.parse('http://127.0.0.1:${_server.port}/v1/');

  /// Liefert [items] seitenweise im Spotify-Format (limit/offset/next).
  Object? Function(Uri) paged(String path, List<Object?> items) => (uri) {
        final limit = int.parse(uri.queryParameters['limit'] ?? '50');
        final offset = int.parse(uri.queryParameters['offset'] ?? '0');
        final end = (offset + limit).clamp(0, items.length);
        return {
          'items': items.sublist(offset, end),
          'total': items.length,
          'next': end < items.length ? '$base$path?limit=$limit&offset=$end' : null,
        };
      };

  void _listen() {
    _server.listen((req) async {
      final path = req.uri.path.replaceFirst('/v1/', '');
      requested.add(path);
      final handler = routes[path];
      if (handler == null) {
        req.response.statusCode = 404;
      } else {
        final body = handler(req.uri);
        if (body is int) {
          req.response.statusCode = body;
        } else {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(body));
        }
      }
      await req.response.close();
    });
  }

  Future<void> close() => _server.close(force: true);
}

void main() {
  group('Parser', () {
    test('Track mit ISRC, Album und Cover', () {
      final t = SpotifyApi.parseTrack(track('t1', 'One More Time', isrc: 'gbduw0000059'))!;
      expect(t.id, 't1');
      expect(t.isrc, 'GBDUW0000059');
      expect(t.album!.title, 'Album von Daft Punk');
      expect(t.album!.artworkUrl, 'https://img/1.jpg');
      expect(t.artists.single.id, 'ar-Daft Punk');
    });

    test('lokale Dateien und Podcast-Folgen werden übersprungen', () {
      expect(SpotifyApi.parseTrack({'id': null, 'is_local': true, 'name': 'x'}), isNull);
      expect(SpotifyApi.parseTrack({'id': 'e1', 'type': 'episode', 'name': 'x'}), isNull);
    });

    test('Playlist-Eintrag: neues Feld `item` und altes Feld `track`', () {
      expect(SpotifyApi.parseEntry({'item': track('a', 'A'), 'added_at': '2020-01-02T03:04:05Z'})!.addedAt,
          DateTime.utc(2020, 1, 2, 3, 4, 5));
      expect(SpotifyApi.parseEntry({'track': track('b', 'B')})!.item.id, 'b');
    });

    test('Playlist: eigene lesbar, fremde nicht, kollaborative schon', () {
      Map<String, Object?> pl(String owner, {bool collab = false}) => {
            'id': 'p',
            'name': 'P',
            'owner': {'id': owner, 'display_name': owner},
            'collaborative': collab,
            'snapshot_id': 's',
            'items': {'total': 3},
          };
      expect(SpotifyApi.parsePlaylist(pl('me'), 'me')!.readable, isTrue);
      expect(SpotifyApi.parsePlaylist(pl('spotify'), 'me')!.readable, isFalse);
      expect(SpotifyApi.parsePlaylist(pl('freund', collab: true), 'me')!.readable, isTrue);
      expect(SpotifyApi.parsePlaylist(pl('me'), 'me')!.trackCount, 3);
    });

    test('Client-ID-Prüfung', () {
      expect(SpotifyConfig.isValidClientId('0123456789abcdef0123456789ABCDEF'), isTrue);
      expect(SpotifyConfig.isValidClientId('zu-kurz'), isFalse);
    });
  });

  group('Import', () {
    late FakeSpotify spotify;
    late AppDatabase db;
    late JobQueue queue;
    late SpotifyApi api;

    setUp(() async {
      spotify = await FakeSpotify.start();
      db = AppDatabase.inMemory();
      queue = JobQueue(db)..start();
      api = SpotifyApi(ApiClient(baseUri: spotify.base, sleep: (_) async {}));
      queue.register(
        SpotifyImporter.jobType,
        (ctx) => SpotifyImporter(db: db, api: api).run(ctx),
      );

      final liked = [
        for (var i = 0; i < 120; i++) {'added_at': '2020-01-01T00:00:00Z', 'track': track('l$i', 'Like $i')},
      ];
      final r = spotify.routes;
      r['me'] = (_) => {'id': 'me', 'display_name': 'Tom'};
      r['me/tracks'] = spotify.paged('me/tracks', liked);
      r['me/albums'] = spotify.paged('me/albums', [
        {'added_at': '2021-01-01T00:00:00Z', 'album': track('x', 'x')['album']},
      ]);
      r['me/following'] = (_) => {
            'artists': {
              'items': [
                {'id': 'ar-Justice', 'name': 'Justice'},
              ],
              'next': null,
            },
          };
      r['me/playlists'] = spotify.paged('me/playlists', [
        {'id': 'own', 'name': 'Meine', 'owner': {'id': 'me'}, 'snapshot_id': 's1'},
        {'id': 'foreign', 'name': 'Fremd', 'owner': {'id': 'spotify'}, 'snapshot_id': 'f1'},
      ]);
      r['playlists/own/items'] = spotify.paged('playlists/own/items', [
        {'item': track('l0', 'Like 0')},
        {'item': track('p1', 'Nur in Playlist', artist: 'Justice')},
        {'item': {'id': null, 'is_local': true, 'name': 'lokal'}},
      ]);
    });

    tearDown(() async {
      queue.dispose();
      db.close();
      await spotify.close();
    });

    test('importiert Likes, Alben, Künstler und eigene Playlists', () async {
      final id = queue.enqueue(SpotifyImporter.jobType);
      await queue.idle();
      expect(queue.status(id)!.error, isNull);
      expect(queue.status(id)!.status, JobStatus.done);

      final q = LibraryQuery(db);
      expect(q.trackCount(), 121); // 120 Likes + 1 nur in Playlist
      expect(q.likedCount('spotify'), 120);

      final playlists = {for (final p in q.playlists()) p.name: p};
      expect(playlists['Meine']!.itemCount, 2); // lokale Datei übersprungen
      expect(playlists['Fremd']!.readable, isFalse);
      expect(playlists['Fremd']!.itemCount, 0);
      expect(spotify.requested, isNot(contains('playlists/foreign/items')));

      expect(
        db.raw.select("SELECT COUNT(*) n FROM library_item WHERE entity_type = 'album'").first['n'],
        1,
      );
      expect(
        db.raw.select("SELECT COUNT(*) n FROM library_item WHERE entity_type = 'artist'").first['n'],
        1,
      );
      // Justice existiert nur einmal, obwohl Künstler aus Playlist UND „gefolgt“.
      expect(db.raw.select("SELECT COUNT(*) n FROM artist WHERE name = 'Justice'").first['n'], 1);
    });

    test('zweiter Import: keine Duplikate, unveränderte Playlist wird übersprungen', () async {
      queue.enqueue(SpotifyImporter.jobType);
      await queue.idle();
      spotify.requested.clear();

      queue.enqueue(SpotifyImporter.jobType);
      await queue.idle();

      expect(LibraryQuery(db).trackCount(), 121);
      expect(spotify.requested, isNot(contains('playlists/own/items')));
    });

    test('zurückgenommene Likes werden beim nächsten Import entfernt', () async {
      queue.enqueue(SpotifyImporter.jobType);
      await queue.idle();

      spotify.routes['me/tracks'] = spotify.paged('me/tracks', [
        {'track': track('l0', 'Like 0')},
      ]);
      queue.enqueue(SpotifyImporter.jobType);
      await queue.idle();

      expect(LibraryQuery(db).likedCount('spotify'), 1);
      expect(LibraryQuery(db).trackCount(), 121); // Songs bleiben in der Bibliothek
    });

    test('Playlist mit HTTP 403 wird als nicht lesbar markiert statt abzubrechen', () async {
      spotify.routes['playlists/own/items'] = (_) => 403;
      final id = queue.enqueue(SpotifyImporter.jobType);
      await queue.idle();
      expect(queue.status(id)!.status, JobStatus.done);
      final own = LibraryQuery(db).playlists().firstWhere((p) => p.name == 'Meine');
      expect(own.readable, isFalse);
    });
  });
}
