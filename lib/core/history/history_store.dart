import '../db/app_database.dart';
import '../db/synced_writer.dart';
import '../matching/normalize.dart';

/// Eine Wiedergabe aus einer Quelle (Spotify-Export, Last.fm).
class PlayRecord {
  const PlayRecord({
    required this.ts,
    required this.msPlayed,
    required this.title,
    required this.artist,
    this.album,
    this.spotifyTrackId,
    this.platform,
    this.skipped,
    this.reasonStart,
    this.reasonEnd,
  });

  /// Spotify: Ende der Wiedergabe. Last.fm: Scrobble-Zeit.
  final DateTime ts;

  /// Gehörte Zeit; bei Last.fm unbekannt (0).
  final int msPlayed;
  final String title;
  final String artist;
  final String? album;
  final String? spotifyTrackId;
  final String? platform;
  final bool? skipped;
  final String? reasonStart;
  final String? reasonEnd;
}

/// Erster Künstler aus Angaben wie „A feat. B“, „A & B“, „A, B“.
String primaryArtist(String artist) {
  final first = artist.split(_artistSplit).first.trim();
  return first.isEmpty ? artist.trim() : first;
}

final _artistSplit = RegExp(r',\s|;\s*|\s+(?:feat\.?|ft\.?|featuring|&|and|x|vs\.?|with)\s+', caseSensitive: false);

/// Vergleichsschlüssel für einen Song: Künstler | Titelkern | Fassung.
/// Dieselbe Wiedergabe aus Spotify und Last.fm ergibt denselben Schlüssel.
String songKey(String artist, String title) {
  final a = normalizeArtist(primaryArtist(artist));
  final t = normalizeTitle(title);
  final flags = (t.flags.map((f) => f.name).toList()..sort()).join(',');
  return flags.isEmpty ? '$a|${t.base}' : '$a|${t.base}|$flags';
}

/// Ordnet Wiedergaben Songs der Bibliothek zu: über die Spotify-ID (auch
/// über den Abgleich), sonst über Künstler + Titel.
class TrackLinker {
  TrackLinker(AppDatabase db) {
    for (final r in db.raw.select(
      "SELECT service_track_id, track_id FROM match WHERE service = 'spotify' "
      "AND status IN ('auto', 'confirmed') AND deleted_at IS NULL",
    )) {
      _bySpotifyId[r['service_track_id'] as String] = r['track_id'] as String;
    }
    // Eigene Spotify-Daten haben Vorrang vor dem Abgleich.
    for (final r in db.raw.select(
      "SELECT s.service_track_id, s.track_id FROM service_track s JOIN track t ON t.id = s.track_id "
      "WHERE s.service = 'spotify' AND t.deleted_at IS NULL",
    )) {
      _bySpotifyId[r['service_track_id'] as String] = r['track_id'] as String;
    }
    for (final r in db.raw.select('''
      SELECT t.id, t.title, t.version,
             (SELECT a.name FROM track_artist ta JOIN artist a ON a.id = ta.artist_id
               WHERE ta.track_id = t.id ORDER BY ta.position LIMIT 1) AS artist
        FROM track t WHERE t.deleted_at IS NULL ORDER BY t.created_at''')) {
      final artist = r['artist'] as String?;
      if (artist == null) continue;
      final version = r['version'] as String?;
      final title = version == null || version.isEmpty ? r['title'] as String : '${r['title']} ($version)';
      _byKey.putIfAbsent(songKey(artist, title), () => r['id'] as String);
    }
  }

  final _bySpotifyId = <String, String>{};
  final _byKey = <String, String>{};

  String? trackFor({String? spotifyTrackId, String? key}) =>
      (spotifyTrackId == null ? null : _bySpotifyId[spotifyTrackId]) ?? (key == null ? null : _byKey[key]);
}

/// Speichert die Hörhistorie (`play_event`).
class HistoryStore {
  HistoryStore(this.db, {DateTime Function()? now}) : _w = SyncedWriter(db, now: now);

  static const spotify = 'spotify';
  static const lastfm = 'lastfm';

  /// Spotify-Einträge ohne Track-ID (Kontodaten-Export) gelten als dieselbe
  /// Wiedergabe wie ein Eintrag mit ID, wenn das Ende so nah beieinander liegt.
  static const sameSpotifyPlay = Duration(seconds: 90);

  /// Toleranz um das Spotify-Wiedergabefenster (Pflichtenheft 3.3a).
  static const scrobbleTolerance = Duration(seconds: 120);

  final AppDatabase db;
  final SyncedWriter _w;

  int count({String? source}) => db.raw.select(
        'SELECT count(*) AS n FROM play_event WHERE deleted_at IS NULL'
        '${source == null ? '' : ' AND source = ?'}',
        [?source],
      ).first['n'] as int;

  /// Übernimmt Wiedergaben, schon vorhandene werden übersprungen.
  /// Gibt die Zahl der neuen Einträge zurück.
  int insert(String source, Iterable<PlayRecord> records, TrackLinker linker) {
    return db.transaction(() {
      final before = count(source: source);
      for (final r in records) {
        final key = songKey(r.artist, r.title);
        _w.insert(
          'play_event',
          {
            'track_id': linker.trackFor(spotifyTrackId: r.spotifyTrackId, key: key),
            'service_track_uri': r.spotifyTrackId == null ? null : 'spotify:track:${r.spotifyTrackId}',
            'ts': r.ts.millisecondsSinceEpoch,
            'ms_played': r.msPlayed,
            'source': source,
            'platform': r.platform,
            'skipped': r.skipped == null ? null : (r.skipped! ? 1 : 0),
            'reason_start': r.reasonStart,
            'reason_end': r.reasonEnd,
            'title': r.title,
            'artist': r.artist,
            'album': r.album,
            'song_key': key,
          },
          orIgnore: true,
        );
      }
      return count(source: source) - before;
    });
  }

  /// Ordnet bisher nicht zugeordnete Wiedergaben neu zu (z. B. nach einem
  /// Bibliotheks-Import). Gibt die Zahl der neu zugeordneten zurück.
  int relink(TrackLinker linker) {
    final rows = db.raw.select(
      'SELECT id, service_track_uri, song_key FROM play_event WHERE track_id IS NULL AND deleted_at IS NULL',
    );
    var linked = 0;
    db.transaction(() {
      for (final r in rows) {
        final uri = r['service_track_uri'] as String?;
        final trackId = linker.trackFor(
          spotifyTrackId: uri?.split(':').last,
          key: r['song_key'] as String?,
        );
        if (trackId == null) continue;
        _w.update('play_event', r['id'] as String, {'track_id': trackId});
        linked++;
      }
    });
    return linked;
  }

  /// Markiert doppelte Wiedergaben (Pflichtenheft 3.3a):
  /// 1. Spotify ohne Track-ID (Kontodaten) neben Spotify mit Track-ID.
  /// 2. Last.fm-Scrobble im Fenster einer Spotify-Wiedergabe desselben Songs.
  /// Der Spotify-Eintrag mit echter Hördauer gewinnt.
  int markDuplicates() {
    final refs = <String, List<_Ref>>{};
    final loose = <_Ref>[];
    for (final r in db.raw.select(
      'SELECT id, song_key, ts, ms_played, service_track_uri FROM play_event '
      "WHERE source = 'spotify' AND deleted_at IS NULL AND duplicate_of IS NULL AND song_key IS NOT NULL",
    )) {
      final ref = _Ref(r['id'] as String, r['song_key'] as String, r['ts'] as int, r['ms_played'] as int);
      if (r['service_track_uri'] == null) {
        loose.add(ref);
      } else {
        refs.putIfAbsent(ref.key, () => []).add(ref);
      }
    }
    final marks = <String, String>{};

    final same = sameSpotifyPlay.inMilliseconds;
    for (final l in loose) {
      final hit = refs[l.key]?.where((r) => (r.end - l.end).abs() <= same).firstOrNull;
      if (hit != null) {
        marks[l.id] = hit.id;
      } else {
        refs.putIfAbsent(l.key, () => []).add(l);
      }
    }

    final tol = scrobbleTolerance.inMilliseconds;
    for (final r in db.raw.select(
      "SELECT id, song_key, ts FROM play_event WHERE source = 'lastfm' AND deleted_at IS NULL "
      'AND duplicate_of IS NULL AND song_key IS NOT NULL',
    )) {
      final ts = r['ts'] as int;
      final hit = refs[r['song_key']]?.where((s) => ts >= s.start - tol && ts <= s.end + tol).firstOrNull;
      if (hit != null) marks[r['id'] as String] = hit.id;
    }

    db.transaction(() {
      marks.forEach((id, of) => _w.update('play_event', id, {'duplicate_of': of}));
    });
    return marks.length;
  }

  /// Zeitpunkt der neuesten Wiedergabe einer Quelle.
  DateTime? latest(String source) {
    final ms = db.raw.select(
      'SELECT max(ts) AS ts FROM play_event WHERE source = ? AND deleted_at IS NULL',
      [source],
    ).first['ts'] as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }
}

class _Ref {
  _Ref(this.id, this.key, this.end, int msPlayed) : start = end - msPlayed;
  final String id;
  final String key;
  final int start;
  final int end;
}
