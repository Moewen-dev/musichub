import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/history/history_store.dart';
import 'package:musichub/core/jobs/job_queue.dart';
import 'package:musichub/services/spotify/spotify_history_importer.dart';

Map<String, Object?> _extended(String ts, String title, {int ms = 180000, String? uri, String artist = 'Daft Punk'}) => {
      'ts': ts,
      'platform': 'windows',
      'ms_played': ms,
      'master_metadata_track_name': title,
      'master_metadata_album_artist_name': artist,
      'master_metadata_album_album_name': 'Discovery',
      'spotify_track_uri': uri,
      'episode_name': null,
      'reason_start': 'trackdone',
      'reason_end': 'trackdone',
      'shuffle': false,
      'skipped': false,
    };

final _audio = jsonEncode([
  _extended('2024-05-01T10:03:00Z', 'One More Time', uri: 'spotify:track:t1'),
  _extended('2024-05-01T10:06:00Z', 'Aerodynamic', uri: 'spotify:track:t2', ms: 4000),
  // Podcast-Folge: kein Songtitel.
  {..._extended('2024-05-01T11:00:00Z', 'x'), 'master_metadata_track_name': null, 'episode_name': 'Folge 1'},
]);

final _account = jsonEncode([
  {'endTime': '2024-05-01 10:03', 'artistName': 'Daft Punk', 'trackName': 'One More Time', 'msPlayed': 180000},
  {'endTime': '2024-06-01 09:00', 'artistName': 'Justice', 'trackName': 'Genesis', 'msPlayed': 240000},
]);

void main() {
  test('Parser: erweiterte Historie, Podcasts übersprungen', () {
    final records = SpotifyHistoryImporter.parseFiles({'Streaming_History_Audio_2024.json': _audio});
    expect(records.map((r) => (r.title, r.spotifyTrackId, r.msPlayed)), [
      ('One More Time', 't1', 180000),
      ('Aerodynamic', 't2', 4000),
    ]);
    expect(records.first.ts, DateTime.utc(2024, 5, 1, 10, 3));
    expect(records.first.album, 'Discovery');
  });

  test('Parser: alte endsong-Dateien (stats.fm) und Kontodaten', () {
    expect(SpotifyHistoryImporter.parseFiles({'endsong_0.json': _audio}), hasLength(2));
    final account = SpotifyHistoryImporter.parseFiles({'StreamingHistory_music_0.json': _account});
    expect(account.map((r) => (r.title, r.ts)), [
      ('One More Time', DateTime.utc(2024, 5, 1, 10, 3)),
      ('Genesis', DateTime.utc(2024, 6, 1, 9)),
    ]);
    // Mit erweiterten Dateien zusammen: Kontodaten werden ignoriert.
    expect(
      SpotifyHistoryImporter.parseFiles({'endsong_0.json': _audio, 'StreamingHistory0.json': _account}),
      hasLength(2),
    );
    // Podcasts der Kontodaten und fremde Dateien bleiben außen vor.
    expect(SpotifyHistoryImporter.parseFiles({'StreamingHistory_podcast_0.json': _account, 'x.json': '[]'}), isEmpty);
  });

  group('Import-Job', () {
    late Directory dir;
    late AppDatabase db;
    late JobQueue queue;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('mh_history');
      db = AppDatabase.inMemory();
      queue = JobQueue(db)..start();
      queue.register(
        SpotifyHistoryImporter.jobType,
        (ctx) => SpotifyHistoryImporter(db: db, useIsolate: false).run(ctx),
      );
    });
    tearDown(() {
      queue.dispose();
      db.close();
      dir.deleteSync(recursive: true);
    });

    Future<JobUpdate> runWith(List<String> paths) async {
      final id = queue.enqueue(SpotifyHistoryImporter.jobType, {'paths': paths});
      await queue.idle();
      return queue.status(id)!;
    }

    test('ZIP und lose JSON-Dateien, zweimal ohne Doppelte', () async {
      final archive = Archive();
      final bytes = utf8.encode(_audio);
      archive.add(ArchiveFile('Spotify Extended Streaming History/Streaming_History_Audio_2024.json', bytes.length, bytes));
      final zip = File('${dir.path}/my_spotify_data.zip')..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
      for (var i = 0; i < 2; i++) {
        final s = await runWith([zip.path]);
        expect(s.status, JobStatus.done, reason: s.error);
      }
      expect(HistoryStore(db).count(source: 'spotify'), 2);

      // Später die Kontodaten-Fassung: dieselbe Wiedergabe wird als doppelt erkannt.
      final json = File('${dir.path}/StreamingHistory_music_0.json')..writeAsStringSync(_account);
      expect((await runWith([json.path])).status, JobStatus.done);
      expect(HistoryStore(db).count(source: 'spotify'), 4);
      expect(db.raw.select('SELECT count(*) n FROM play_event WHERE duplicate_of IS NOT NULL').first['n'], 1);
    });

    test('Datei ohne Hörhistorie → verständlicher Fehler', () async {
      final f = File('${dir.path}/YourLibrary.json')..writeAsStringSync('{}');
      final s = await runWith([f.path]);
      expect(s.status, JobStatus.failed);
      expect(s.error, contains('Keine Hörhistorie gefunden'));
    });
  });
}
