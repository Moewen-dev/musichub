import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/jobs/job_queue.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/services/spotify/spotify_export_importer.dart';

final _library = jsonEncode({
  'tracks': [
    {'artist': 'Daft Punk', 'album': 'Discovery', 'track': 'One More Time', 'uri': 'spotify:track:t1'},
    {'artist': 'Daft Punk', 'album': 'Discovery', 'track': 'Aerodynamic', 'uri': 'spotify:track:t2'},
    {'artist': 'Lokal', 'album': 'x', 'track': 'Ohne URI'},
  ],
  'albums': [
    {'artist': 'Daft Punk', 'album': 'Discovery', 'uri': 'spotify:album:al1'},
  ],
  'artists': [
    {'name': 'Justice', 'uri': 'spotify:artist:ar1'},
  ],
  'shows': [],
  'episodes': [],
});

final _playlists = jsonEncode({
  'playlists': [
    {
      'name': 'Roadtrip',
      'lastModifiedDate': '2023-06-01',
      'description': null,
      'items': [
        {
          'track': {
            'trackName': 'Aerodynamic',
            'artistName': 'Daft Punk',
            'albumName': 'Discovery',
            'trackUri': 'spotify:track:t2',
          },
          'episode': null,
          'localTrack': null,
          'addedDate': '2022-05-01',
        },
        {
          'track': null,
          'episode': {'episodeName': 'Podcast'},
          'addedDate': '2022-05-02',
        },
        {
          'track': {
            'trackName': 'D.A.N.C.E.',
            'artistName': 'Justice',
            'albumName': '†',
            'trackUri': 'spotify:track:t3',
          },
          'addedDate': '2022-05-03',
        },
      ],
    },
  ],
});

List<int> _zip(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, content) {
    final bytes = utf8.encode(content);
    archive.add(ArchiveFile(name, bytes.length, bytes));
  });
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  test('Parser liest Likes, Alben, Künstler und Playlists aus dem ZIP', () {
    final data = SpotifyExportImporter.parseZip(Uint8List.fromList(_zip({
      'Spotify Account Data/YourLibrary.json': _library,
      'Spotify Account Data/Playlist1.json': _playlists,
      'Spotify Account Data/Userdata.json': '{}',
    })));
    expect(data.likedTracks.map((t) => t.id), ['t1', 't2']);
    expect(data.albums.single.id, 'al1');
    expect(data.artists.single.name, 'Justice');
    final (playlist, entries) = data.playlists.single;
    expect(playlist.name, 'Roadtrip');
    expect(entries.map((e) => e.item.title), ['Aerodynamic', 'D.A.N.C.E.']);
    expect(entries.first.addedAt, DateTime(2022, 5, 1));
  });

  test('ungültige Datei → verständlicher Fehler', () {
    expect(
      () => SpotifyExportImporter.parseZip(Uint8List.fromList(utf8.encode('kein zip'))),
      throwsA(isA<SpotifyExportException>()),
    );
  });

  group('Job', () {
    late Directory dir;
    late AppDatabase db;
    late JobQueue queue;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('musichub_export_');
      db = AppDatabase.inMemory();
      queue = JobQueue(db)..start();
      queue.register(SpotifyExportImporter.jobType, (ctx) => SpotifyExportImporter(db: db).run(ctx));
    });
    tearDown(() {
      queue.dispose();
      db.close();
      dir.deleteSync(recursive: true);
    });

    String writeZip(Map<String, String> files) {
      final f = File('${dir.path}${Platform.pathSeparator}my_spotify_data.zip')
        ..writeAsBytesSync(_zip(files));
      return f.path;
    }

    test('importiert in die Bibliothek, zweimal ohne Duplikate', () async {
      final path = writeZip({'YourLibrary.json': _library, 'Playlist1.json': _playlists});
      for (var run = 0; run < 2; run++) {
        final id = queue.enqueue(SpotifyExportImporter.jobType, {'path': path});
        await queue.idle();
        expect(queue.status(id)!.status, JobStatus.done, reason: queue.status(id)!.error);
      }
      final q = LibraryQuery(db);
      expect(q.trackCount(), 3);
      expect(q.likedCount('spotify'), 2);
      final pl = q.playlists().single;
      expect(pl.name, 'Roadtrip');
      expect(pl.itemCount, 2);
      // Album aus Likes und aus „gespeicherte Alben“ ist dasselbe.
      expect(db.raw.select("SELECT COUNT(*) n FROM album WHERE title = 'Discovery'").first['n'], 1);
    });

    test('falscher Export (z. B. nur Streaming-Historie) → Job schlägt mit Hinweis fehl', () async {
      final path = writeZip({'Streaming_History_Audio_2020.json': '[]'});
      final id = queue.enqueue(SpotifyExportImporter.jobType, {'path': path});
      await queue.idle();
      expect(queue.status(id)!.status, JobStatus.failed);
      expect(queue.status(id)!.error, contains('Kontodaten'));
    });
  });
}
