import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/history/history_stats.dart';
import 'package:musichub/core/history/history_store.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/model/remote.dart';

PlayRecord play(String artist, String title, DateTime ts, {int ms = 200000, String? id, String? album}) =>
    PlayRecord(ts: ts, msPlayed: ms, title: title, artist: artist, spotifyTrackId: id, album: album);

PlayRecord scrobble(String artist, String title, DateTime ts) =>
    PlayRecord(ts: ts, msPlayed: 0, title: title, artist: artist);

void main() {
  late AppDatabase db;
  late HistoryStore store;
  final t0 = DateTime.utc(2025, 3, 10, 12);

  setUp(() {
    db = AppDatabase.inMemory();
    store = HistoryStore(db);
  });
  tearDown(() => db.close());

  group('songKey', () {
    test('gleicher Song aus verschiedenen Quellen → gleicher Schlüssel', () {
      expect(songKey('Daft Punk', 'One More Time - Radio Edit'), songKey('Daft Punk', 'One More Time'));
      expect(songKey('Calvin Harris feat. Rihanna', 'This Is What You Came For'),
          songKey('Calvin Harris', 'This Is What You Came For'));
      expect(songKey('The Weeknd', 'Blinding Lights'), songKey('Weeknd', 'Blinding Lights'));
    });

    test('Remix bleibt eigener Song', () {
      expect(songKey('A', 'Song (Remix)'), isNot(songKey('A', 'Song')));
    });
  });

  test('Import ohne Doppelte, Zuordnung über Spotify-ID und über Titel', () {
    final w = LibraryWriter(db);
    final viaId = w.upsertTrack(const RemoteTrack(
        service: 'spotify', id: 'sp1', title: 'One More Time', artists: [RemoteArtist(name: 'Daft Punk')]));
    final viaName = w.upsertTrack(const RemoteTrack(
        service: 'tidal', id: 'td9', title: 'Genesis', artists: [RemoteArtist(name: 'Justice')]));

    final records = [
      play('Daft Punk', 'One More Time', t0, id: 'sp1'),
      play('Justice', 'Genesis', t0.add(const Duration(minutes: 5))),
      play('Unbekannt', 'Irgendwas', t0.add(const Duration(minutes: 9))),
    ];
    expect(store.insert(HistoryStore.spotify, records, TrackLinker(db)), 3);
    expect(store.insert(HistoryStore.spotify, records, TrackLinker(db)), 0, reason: 'zweiter Import');

    final linked = {
      for (final r in db.raw.select('SELECT title, track_id FROM play_event')) r['title']: r['track_id'],
    };
    expect(linked, {'One More Time': viaId, 'Genesis': viaName, 'Irgendwas': null});

    // Song kommt später in die Bibliothek → nachträglich zugeordnet.
    final later = w.upsertTrack(const RemoteTrack(
        service: 'tidal', id: 'td10', title: 'Irgendwas', artists: [RemoteArtist(name: 'Unbekannt')]));
    expect(store.relink(TrackLinker(db)), 1);
    expect(db.raw.select("SELECT track_id FROM play_event WHERE title = 'Irgendwas'").first['track_id'], later);
  });

  test('Doppelte Wiedergaben: Last.fm im Spotify-Fenster, Kontodaten neben erweitertem Export', () {
    final linker = TrackLinker(db);
    // Spotify: Ende t0, 3:20 gehört → Start t0 − 200 s.
    store.insert(HistoryStore.spotify, [play('Daft Punk', 'One More Time', t0, id: 'sp1')], linker);
    store.insert(HistoryStore.spotify, [
      // Kontodaten-Fassung derselben Wiedergabe (minutengenau, ohne ID).
      play('Daft Punk', 'One More Time', DateTime.utc(2025, 3, 10, 12, 0)),
    ], linker);
    store.insert(HistoryStore.lastfm, [
      scrobble('Daft Punk', 'One More Time', t0.subtract(const Duration(seconds: 200))), // Start → doppelt
      scrobble('Daft Punk', 'One More Time', t0.add(const Duration(minutes: 30))), // später → echt
      scrobble('Justice', 'Genesis', t0), // anderer Song → echt
    ], linker);

    expect(store.markDuplicates(), 2);
    expect(store.markDuplicates(), 0, reason: 'schon markiert');
    final stats = HistoryStats(db);
    expect(stats.summary(const StatsRange.all()).plays, 3);
  });

  group('Statistiken', () {
    setUp(() {
      final linker = TrackLinker(db);
      store.insert(HistoryStore.spotify, [
        play('Daft Punk', 'One More Time', DateTime.utc(2025, 1, 5, 10), album: 'Discovery'),
        play('Daft Punk', 'One More Time', DateTime.utc(2025, 1, 6, 10), album: 'Discovery'),
        play('Daft Punk', 'Aerodynamic', DateTime.utc(2025, 2, 1, 10), album: 'Discovery'),
        play('Daft Punk', 'Aerodynamic', DateTime.utc(2025, 2, 2, 10), ms: 5000), // übersprungen
        play('Justice', 'Genesis', DateTime.utc(2025, 3, 1, 10), album: '†'),
      ], linker);
      store.insert(HistoryStore.lastfm, [
        scrobble('Justice feat. Someone', 'Genesis', DateTime.utc(2025, 3, 20, 10)),
        scrobble('Justice', 'Genesis', DateTime.utc(2025, 1, 5, 18)), // Tag mit Spotify-Daten
      ], linker);
      db.raw.execute(
        'INSERT INTO lastfm_track_info (song_key, duration_ms, fetched_at) VALUES (?, 240000, 0)',
        [songKey('Justice', 'Genesis')],
      );
    });

    test('Zusammenfassung zählt ab 30 s, Last.fm-Dauer aus track.getInfo', () {
      final s = HistoryStats(db).summary(const StatsRange.all());
      expect(s.plays, 6);
      expect(s.listenedMs, 4 * 200000 + 2 * 240000);
      expect(s.songs, 3);
      expect(s.artists, 2);
      expect(HistoryStats(db, minPlayMs: 1000).summary(const StatsRange.all()).plays, 7);
    });

    test('Top-Listen', () {
      final stats = HistoryStats(db);
      final tracks = stats.topTracks(const StatsRange.all());
      expect([for (final t in tracks) (t.title, t.plays)], [('Genesis', 3), ('One More Time', 2), ('Aerodynamic', 1)]);
      final artists = stats.topArtists(const StatsRange.all());
      expect([for (final a in artists) (a.title, a.plays)], [('Justice', 3), ('Daft Punk', 3)]);
      expect(stats.topAlbums(const StatsRange.all()).first.title, 'Discovery');
    });

    test('Zeitraum und Zeitachse ohne Lücken', () {
      final stats = HistoryStats(db);
      final feb = StatsRange(from: DateTime(2025, 2), to: DateTime(2025, 3));
      expect(stats.summary(feb).plays, 1);
      final months = stats.timeline(const StatsRange.all(), TimeBucket.month);
      expect([for (final p in months) (p.start.month, p.plays)], [(1, 3), (2, 1), (3, 2)]);
      final weeks = stats.timeline(feb, TimeBucket.week);
      expect(weeks.first.start.weekday, DateTime.monday);
      expect(weeks.fold<int>(0, (s, p) => s + p.plays), 1);
      expect(stats.years(), [2025]);
    });

    test('Last.fm nur für Tage ohne Spotify-Daten', () {
      final s = HistoryStats(db, lastfmOnlyGaps: true).summary(const StatsRange.all());
      expect(s.plays, 5, reason: 'Scrobble vom 5.1. fällt weg');
    });
  });
}
