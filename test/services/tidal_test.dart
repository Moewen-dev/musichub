import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/jobs/job_queue.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/core/net/api_client.dart';
import 'package:musichub/services/tidal/tidal_api.dart';
import 'package:musichub/services/tidal/tidal_importer.dart';

/// Tidal-Katalog für die Tests: Track-ID → (Titel, Künstler, ISRC).
const catalog = {
  '100': ('One More Time', 'Daft Punk', 'GBDUW0000059'),
  '101': ('Aerodynamic', 'Daft Punk', 'GBDUW0000060'),
  '102': ('D.A.N.C.E.', 'Justice', 'FR0NT0700010'),
  '103': ('Genesis', 'Justice', 'FR0NT0700020'),
};

Map<String, Object?> trackResource(String id) {
  final (title, artist, isrc) = catalog[id]!;
  return {
    'id': id,
    'type': 'tracks',
    'attributes': {
      'title': title,
      'version': id == '101' ? 'Remastered' : null,
      'isrc': isrc,
      'duration': 'PT3M32S',
      'explicit': false,
      'availability': ['STREAM', 'DJ'],
    },
    'relationships': {
      'artists': {
        'data': [
          {'id': 'ar-$artist', 'type': 'artists'},
        ],
      },
      'albums': {
        'data': [
          {'id': 'al-$artist', 'type': 'albums'},
        ],
      },
    },
  };
}

Map<String, Object?> artistResource(String artist) =>
    {'id': 'ar-$artist', 'type': 'artists', 'attributes': {'name': artist}};

Map<String, Object?> albumResource(String artist) => {
      'id': 'al-$artist',
      'type': 'albums',
      'attributes': {'title': 'Album von $artist', 'releaseDate': '2007-06-11'},
      'relationships': {
        'artists': {
          'data': [
            {'id': 'ar-$artist', 'type': 'artists'},
          ],
        },
      },
    };

/// Simuliert die Tidal-API inkl. Cursor-Paginierung und `filter[id]`.
class FakeTidal {
  FakeTidal._(this._server);

  static Future<FakeTidal> start() async =>
      FakeTidal._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0)).._listen();

  final HttpServer _server;
  final requests = <Uri>[];
  final acceptHeaders = <String?>{};
  List<Map<String, Object?>> favorites = [];
  Map<String, List<Map<String, Object?>>> playlistItems = {};
  int pageSize = 2;

  /// Künstler, die Tidal in `included` weglässt (echtes Verhalten bei Features).
  Set<String> omitIncluded = {};

  /// Typ der zweiten Sammlungs-Playlist (`MIX` = Radio).
  String secondType = 'EDITORIAL';

  Uri get base => Uri.parse('http://127.0.0.1:${_server.port}/v2/');

  Map<String, Object?> _page(String path, List<Map<String, Object?>> items, Uri uri, {List<Object?> included = const []}) {
    final cursor = int.tryParse(uri.queryParameters['page[cursor]'] ?? '') ?? 0;
    final end = (cursor + pageSize).clamp(0, items.length);
    return {
      'data': items.sublist(cursor, end),
      'included': included,
      'links': {
        'self': '/$path',
        if (end < items.length) 'next': '/$path?page[cursor]=$end',
      },
    };
  }

  Object? handle(Uri uri) {
    final path = uri.path.replaceFirst('/v2/', '');
    switch (path) {
      case 'users/me':
        return {
          'data': {'id': 'u1', 'type': 'users', 'attributes': {'username': 'tom', 'country': 'DE'}},
        };
      case 'userCollectionTracks/me/relationships/items':
        return _page(path, favorites, uri);
      case 'userCollectionAlbums/me/relationships/items':
        return _page(path, [
          {'id': 'al-Justice', 'type': 'albums', 'meta': {'addedAt': '2024-01-01T00:00:00Z'}},
        ], uri);
      case 'userCollectionArtists/me/relationships/items':
        return _page(path, [
          {'id': 'ar-Daft Punk', 'type': 'artists', 'meta': {'addedAt': '2024-01-01T00:00:00Z'}},
        ], uri);
      case 'playlists':
        return _page(path, [
          {
            'id': 'pl-own',
            'type': 'playlists',
            'attributes': {'name': 'Tidal Mix', 'lastModifiedAt': '2025-05-05T10:00:00Z', 'numberOfItems': 3},
          },
        ], uri);
      case 'userCollectionPlaylists/me/relationships/items':
        return _page(path, [
          {'id': 'pl-own', 'type': 'playlists'},
          {'id': 'pl-editorial', 'type': 'playlists'},
        ], uri, included: [
          {
            'id': 'pl-own',
            'type': 'playlists',
            'attributes': {'name': 'Tidal Mix', 'lastModifiedAt': '2025-05-05T10:00:00Z'},
          },
          {
            'id': 'pl-editorial',
            'type': 'playlists',
            'attributes': {'name': 'French Touch', 'lastModifiedAt': '2025-01-01T00:00:00Z', 'playlistType': secondType},
          },
        ]);
      case 'tracks':
        final ids = uri.queryParametersAll['filter[id]'] ?? const [];
        if (ids.length > 20) return 400;
        final tracks = [for (final id in ids) if (catalog.containsKey(id)) trackResource(id)];
        final artists = {for (final id in ids) if (catalog.containsKey(id)) catalog[id]!.$2};
        return {
          'data': tracks,
          'included': [
            for (final a in artists) ...[if (!omitIncluded.contains(a)) artistResource(a), albumResource(a)],
          ],
          'links': {'self': '/tracks'},
        };
      case 'albums':
        return {
          'data': [albumResource('Justice')],
          'included': [artistResource('Justice')],
        };
      case 'artists':
        final ids = uri.queryParametersAll['filter[id]'] ?? const ['ar-Daft Punk'];
        return {'data': [for (final id in ids) artistResource(id.substring(3))]};
    }
    final m = RegExp(r'^playlists/([^/]+)/relationships/items$').firstMatch(path);
    if (m != null) {
      final items = playlistItems[m[1]];
      return items == null ? 404 : _page(path, items, uri);
    }
    return 404;
  }

  void _listen() {
    _server.listen((req) async {
      requests.add(req.uri);
      acceptHeaders.add(req.headers.value('accept'));
      final body = handle(req.uri);
      if (body is int) {
        req.response.statusCode = body;
      } else {
        req.response.headers.contentType = ContentType('application', 'vnd.api+json');
        req.response.write(jsonEncode(body));
      }
      await req.response.close();
    });
  }

  Future<void> close() => _server.close(force: true);
}

Map<String, Object?> ref(String id, {String type = 'tracks', String added = '2024-03-01T12:00:00Z'}) =>
    {'id': id, 'type': type, 'meta': {'addedAt': added, 'itemId': 'item-$id'}};

void main() {
  group('Parser', () {
    test('ISO-8601-Dauer', () {
      expect(TidalApi.parseIsoDuration('PT2M58S'), 178000);
      expect(TidalApi.parseIsoDuration('PT1H2M3.5S'), 3723500);
      expect(TidalApi.parseIsoDuration('PT45S'), 45000);
      expect(TidalApi.parseIsoDuration('quatsch'), isNull);
    });

    test('relativer next-Link', () {
      expect(TidalApi.relativeNext('/playlists?page[cursor]=abc'), 'playlists?page[cursor]=abc');
      expect(TidalApi.relativeNext('/v2/playlists?page[cursor]=abc'), 'playlists?page[cursor]=abc');
      expect(TidalApi.relativeNext(null), isNull);
    });

    test('Client-ID-Plausibilität', () {
      expect(TidalConfig.isValidClientId('aBcD1234efGH'), isTrue);
      expect(TidalConfig.isValidClientId('kurz'), isFalse);
      expect(TidalConfig.isValidClientId('mit leerzeichen 123'), isFalse);
    });
  });

  group('Import', () {
    late FakeTidal tidal;
    late AppDatabase db;
    late JobQueue queue;

    setUp(() async {
      tidal = await FakeTidal.start();
      db = AppDatabase.inMemory();
      queue = JobQueue(db)..start();
      final api = TidalApi(ApiClient(
        baseUri: tidal.base,
        defaultHeaders: TidalConfig.headers,
        sleep: (_) async {},
      ));
      queue.register(TidalImporter.jobType, (ctx) => TidalImporter(db: db, api: api).run(ctx));

      tidal.favorites = [ref('100'), ref('101'), ref('v1', type: 'videos'), ref('102')];
      tidal.playlistItems = {
        'pl-own': [ref('102'), ref('103'), ref('100')],
        'pl-editorial': [ref('103')],
      };
    });

    tearDown(() async {
      queue.dispose();
      db.close();
      await tidal.close();
    });

    Future<void> runImport() async {
      final id = queue.enqueue(TidalImporter.jobType);
      await queue.idle();
      expect(queue.status(id)!.error, isNull);
      expect(queue.status(id)!.status, JobStatus.done);
    }

    test('importiert Favoriten, Alben, Künstler und Playlists', () async {
      await runImport();
      final q = LibraryQuery(db);

      expect(q.trackCount(), 4);
      expect(q.likedCount('tidal'), 3); // Video übersprungen
      final titles = q.tracks(sort: LibrarySort.title).map((r) => r.title).toList();
      expect(titles, contains('Aerodynamic (Remastered)'));
      expect(q.tracks().first.durationMs, 212000);

      final playlists = {for (final p in q.playlists()) p.name: p};
      expect(playlists['Tidal Mix']!.itemCount, 3);
      expect(playlists['French Touch']!.itemCount, 1);
      expect(playlists['French Touch']!.owner, 'TIDAL');
      final order = q.tracks(playlistId: playlists['Tidal Mix']!.id).map((r) => r.title);
      expect(order, ['D.A.N.C.E.', 'Genesis', 'One More Time']);

      expect(tidal.acceptHeaders, {'application/vnd.api+json'});
      expect(db.raw.select("SELECT COUNT(*) n FROM library_item WHERE service='tidal' AND entity_type='album'").first['n'], 1);
      expect(db.raw.select("SELECT COUNT(*) n FROM library_item WHERE service='tidal' AND entity_type='artist'").first['n'], 1);
    });

    test('Paginierung über Cursor und Pakete à 20 IDs', () async {
      // 45 Favoriten, davon nur 4 im Katalog → 3 Detail-Anfragen à max. 20.
      tidal.favorites = [for (var i = 0; i < 45; i++) ref(i < 4 ? '${100 + i}' : 'x$i')];
      tidal.pageSize = 10;
      await runImport();
      final detailCalls = tidal.requests.where((u) => u.path.endsWith('/tracks')).toList();
      expect(detailCalls.length, greaterThanOrEqualTo(3));
      for (final u in detailCalls) {
        expect(u.queryParametersAll['filter[id]']!.length, lessThanOrEqualTo(20));
        expect(u.queryParametersAll['include'], ['artists', 'albums']);
        expect(u.queryParameters['countryCode'], 'DE');
      }
      expect(LibraryQuery(db).likedCount('tidal'), 4);
    });

    test('zweiter Import lädt bekannte Songs nicht erneut', () async {
      await runImport();
      tidal.requests.clear();
      await runImport();
      expect(tidal.requests.where((u) => u.path.endsWith('/tracks')), isEmpty);
      expect(LibraryQuery(db).trackCount(), 4);
    });

    test('Spotify und Tidal: gleiche ISRC → ein Song mit beiden Diensten', () async {
      LibraryWriter(db).upsertTrack(const RemoteTrack(
        service: 'spotify',
        id: 'sp1',
        title: 'One More Time',
        artists: [RemoteArtist(id: 'x', name: 'Daft Punk')],
        isrc: 'GBDUW0000059',
      ));
      await runImport();
      final row = LibraryQuery(db).tracks(search: 'one more').single;
      expect(row.services, {'spotify', 'tidal'});
      expect(LibraryQuery(db).trackCount(), 4);
    });

    test('fehlender Künstler in included wird nachgeladen', () async {
      tidal.omitIncluded = {'Justice'};
      await runImport();
      final justice = LibraryQuery(db).tracks(search: 'genesis').single;
      expect(justice.artists, 'Justice');
      expect(db.raw.select("SELECT count(*) n FROM artist WHERE name = '?'").first['n'], 0);
      expect(tidal.requests.where((u) => u.path.endsWith('/artists') && u.queryParametersAll['filter[id]']!.contains('ar-Justice')),
          isNotEmpty);
    });

    test('Songs mit Künstler „?“ werden beim nächsten Import repariert', () async {
      await runImport();
      // Zustand eines älteren Imports nachstellen: Justice als „?“ gespeichert.
      final w = LibraryWriter(db);
      final unknown = w.upsertArtist('tidal', const RemoteArtist(name: '?'));
      db.raw.execute("UPDATE track_artist SET artist_id = ? WHERE track_id IN "
          "(SELECT track_id FROM service_track WHERE service_track_id IN ('102', '103'))", [unknown]);
      db.raw.execute("UPDATE service_entity SET entity_id = ? WHERE service_id = 'ar-Justice'", [unknown]);
      expect(LibraryQuery(db).tracks(search: 'genesis').single.artists, '?');

      // '103' steht nur in Playlists mit unverändertem Snapshot.
      await runImport();
      final q = LibraryQuery(db);
      expect(q.tracks(search: 'genesis').single.artists, 'Justice');
      expect(q.trackCount(), 4);
      expect(q.tracks(search: 'justice'), hasLength(2));
    });

    test('Radios/Mixe werden übersprungen, alte samt nur dort enthaltener Songs entfernt', () async {
      tidal.playlistItems['pl-own'] = [ref('102'), ref('100')]; // '103' nur im Radio
      await runImport();
      expect(LibraryQuery(db).trackCount(), 4);

      var backups = 0;
      final api = TidalApi(ApiClient(baseUri: tidal.base, defaultHeaders: TidalConfig.headers, sleep: (_) async {}));
      queue.register(
        TidalImporter.jobType,
        (ctx) => TidalImporter(db: db, api: api, beforeRemoval: () => backups++).run(ctx),
      );
      tidal.secondType = 'MIX';
      await runImport();
      final q = LibraryQuery(db);
      expect(q.playlists().map((p) => p.name), ['Tidal Mix']);
      expect(q.trackCount(), 3);
      expect(q.tracks(search: 'genesis'), isEmpty);
      expect(backups, 1);

      // Nochmal: nichts mehr zu entfernen, kein weiteres Backup.
      await runImport();
      expect(backups, 1);

      // Song taucht wieder auf (z. B. als Favorit) → wird wiederhergestellt.
      tidal.favorites = [...tidal.favorites, ref('103')];
      await runImport();
      expect(q.tracks(search: 'genesis'), hasLength(1));
      expect(q.trackCount(), 4);
    });

    test('nicht lesbare Playlist (404) bricht den Import nicht ab', () async {
      tidal.playlistItems.remove('pl-editorial');
      await runImport();
      final p = LibraryQuery(db).playlists().firstWhere((p) => p.name == 'French Touch');
      expect(p.readable, isFalse);
    });
  });
}
