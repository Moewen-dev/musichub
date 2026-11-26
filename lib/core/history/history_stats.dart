import '../db/app_database.dart';
import 'history_store.dart';

/// Zeitraum [from, to); `null` = offen.
class StatsRange {
  const StatsRange({this.from, this.to});
  const StatsRange.all() : from = null, to = null;

  final DateTime? from;
  final DateTime? to;
}

class StatsSummary {
  const StatsSummary({
    required this.plays,
    required this.listenedMs,
    required this.songs,
    required this.artists,
    this.first,
    this.last,
  });

  final int plays;
  final int listenedMs;
  final int songs;
  final int artists;
  final DateTime? first;
  final DateTime? last;
}

/// Ein Eintrag einer Top-Liste.
class TopEntry {
  const TopEntry({
    required this.title,
    this.subtitle,
    this.trackId,
    required this.plays,
    required this.listenedMs,
  });

  final String title;

  /// Künstler (bei Songs und Alben).
  final String? subtitle;

  /// Bibliotheks-Song, falls zugeordnet (nur bei Songs).
  final String? trackId;
  final int plays;
  final int listenedMs;
}

enum TimeBucket { day, week, month, year }

/// Hörzeit in einem Abschnitt der Zeitachse.
class TimelinePoint {
  const TimelinePoint(this.start, this.plays, this.listenedMs);
  final DateTime start;
  final int plays;
  final int listenedMs;
}

/// Auswertungen der Hörhistorie.
///
/// Gezählt wird eine Wiedergabe, wenn sie nicht als doppelt markiert ist und
/// (bei Spotify) mindestens [minPlayMs] lang lief. Last.fm-Scrobbles zählen
/// immer; ihre Dauer kommt aus der Bibliothek oder aus `track.getInfo`.
class HistoryStats {
  HistoryStats(this.db, {this.minPlayMs = defaultMinPlayMs, this.lastfmOnlyGaps = false});

  /// Einstellungen in `meta`.
  static const minPlayKey = 'stats.min_play_ms';
  static const onlyGapsKey = 'stats.lastfm_only_gaps';
  static const defaultMinPlayMs = 30000;

  factory HistoryStats.fromSettings(AppDatabase db) => HistoryStats(
        db,
        minPlayMs: int.tryParse(db.getMeta(minPlayKey) ?? '') ?? defaultMinPlayMs,
        lastfmOnlyGaps: db.getMeta(onlyGapsKey) == '1',
      );

  final AppDatabase db;
  final int minPlayMs;

  /// „Last.fm nur für Zeiträume ohne Spotify-Daten“: Scrobbles an Tagen
  /// (UTC), an denen es Spotify-Wiedergaben gibt, zählen nicht.
  final bool lastfmOnlyGaps;

  static const _day = 86400000;

  /// Gezählte Wiedergaben mit geschätzter Dauer `ms`.
  (String, List<Object?>) _events(StatsRange range) {
    final sql = '''
      WITH ev AS (
        SELECT e.id, e.ts, e.track_id, e.title, e.artist, e.album, e.song_key, e.source,
               CASE WHEN e.ms_played > 0 THEN e.ms_played
                    ELSE coalesce(t.duration_ms, i.duration_ms, 0) END AS ms,
               coalesce(e.track_id, e.song_key, lower(e.title)) AS song,
               substr(e.song_key, 1, instr(e.song_key, '|') - 1) AS artist_key
          FROM play_event e
          LEFT JOIN track t ON t.id = e.track_id
          LEFT JOIN lastfm_track_info i ON i.song_key = e.song_key
         WHERE e.deleted_at IS NULL AND e.duplicate_of IS NULL
           AND e.ts >= ? AND e.ts < ?
           AND (e.source <> '${HistoryStore.spotify}' OR e.ms_played >= ?)
           ${lastfmOnlyGaps ? '''
           AND (e.source <> '${HistoryStore.lastfm}' OR NOT EXISTS (
                 SELECT 1 FROM play_event s
                  WHERE s.source = '${HistoryStore.spotify}' AND s.deleted_at IS NULL
                    AND s.ts >= (e.ts / $_day) * $_day AND s.ts < (e.ts / $_day + 1) * $_day))''' : ''}
      )''';
    return (
      sql,
      [
        range.from?.millisecondsSinceEpoch ?? -0x7fffffffffffffff,
        range.to?.millisecondsSinceEpoch ?? 0x7fffffffffffffff,
        minPlayMs,
      ],
    );
  }

  /// Gibt es überhaupt Hörhistorie?
  bool get hasData =>
      db.raw.select('SELECT 1 FROM play_event WHERE deleted_at IS NULL LIMIT 1').isNotEmpty;

  /// Anzahl Einträge je Quelle (ungefiltert).
  Map<String, int> sources() => {
        for (final r in db.raw.select(
          'SELECT source, count(*) AS n FROM play_event WHERE deleted_at IS NULL GROUP BY source',
        ))
          r['source'] as String: r['n'] as int,
      };

  /// Jahre mit Wiedergaben (Ortszeit), neueste zuerst.
  List<int> years() => [
        for (final r in db.raw.select(
          "SELECT DISTINCT CAST(strftime('%Y', ts / 1000, 'unixepoch', 'localtime') AS INTEGER) AS y "
          'FROM play_event WHERE deleted_at IS NULL ORDER BY y DESC',
        ))
          r['y'] as int,
      ];

  StatsSummary summary(StatsRange range) {
    final (cte, args) = _events(range);
    final r = db.raw.select(
      '$cte SELECT count(*) AS plays, coalesce(sum(ms), 0) AS ms, count(DISTINCT song) AS songs, '
      'count(DISTINCT artist_key) AS artists, min(ts) AS first, max(ts) AS last FROM ev',
      args,
    ).first;
    DateTime? time(Object? ms) => ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int);
    return StatsSummary(
      plays: r['plays'] as int,
      listenedMs: r['ms'] as int,
      songs: r['songs'] as int,
      artists: r['artists'] as int,
      first: time(r['first']),
      last: time(r['last']),
    );
  }

  List<TopEntry> topTracks(StatsRange range, {int limit = 50}) {
    final (cte, args) = _events(range);
    return [
      for (final r in db.raw.select(
        '$cte SELECT max(track_id) AS track_id, max(title) AS title, max(artist) AS artist, '
        'count(*) AS plays, sum(ms) AS ms FROM ev GROUP BY song ORDER BY plays DESC, ms DESC LIMIT ?',
        [...args, limit],
      ))
        TopEntry(
          title: r['title'] as String? ?? '?',
          subtitle: r['artist'] as String?,
          trackId: r['track_id'] as String?,
          plays: r['plays'] as int,
          listenedMs: r['ms'] as int,
        ),
    ];
  }

  List<TopEntry> topArtists(StatsRange range, {int limit = 50}) {
    final (cte, args) = _events(range);
    return [
      for (final r in db.raw.select(
        "$cte SELECT max(artist) AS artist, count(*) AS plays, sum(ms) AS ms FROM ev WHERE artist_key <> '' "
        'GROUP BY artist_key ORDER BY plays DESC, ms DESC LIMIT ?',
        [...args, limit],
      ))
        TopEntry(
          title: primaryArtist(r['artist'] as String? ?? '?'),
          plays: r['plays'] as int,
          listenedMs: r['ms'] as int,
        ),
    ];
  }

  List<TopEntry> topAlbums(StatsRange range, {int limit = 50}) {
    final (cte, args) = _events(range);
    return [
      for (final r in db.raw.select(
        "$cte SELECT max(album) AS album, max(artist) AS artist, count(*) AS plays, sum(ms) AS ms FROM ev "
        "WHERE album IS NOT NULL AND trim(album) <> '' "
        'GROUP BY lower(trim(album)), artist_key ORDER BY plays DESC, ms DESC LIMIT ?',
        [...args, limit],
      ))
        TopEntry(
          title: r['album'] as String,
          subtitle: primaryArtist(r['artist'] as String? ?? ''),
          plays: r['plays'] as int,
          listenedMs: r['ms'] as int,
        ),
    ];
  }

  /// Hörzeit je Abschnitt (Ortszeit), lückenlos von der ersten bis zur
  /// letzten Wiedergabe bzw. über den ganzen [range], falls begrenzt.
  List<TimelinePoint> timeline(StatsRange range, TimeBucket bucket) {
    final (cte, args) = _events(range);
    final byStart = <DateTime, (int, int)>{};
    for (final r in db.raw.select(
      "$cte SELECT strftime('%Y-%m-%d', ts / 1000, 'unixepoch', 'localtime') AS day, "
      'count(*) AS plays, sum(ms) AS ms FROM ev GROUP BY day',
      args,
    )) {
      final start = bucketStart(DateTime.parse(r['day'] as String), bucket);
      final (p, m) = byStart[start] ?? (0, 0);
      byStart[start] = (p + (r['plays'] as int), m + (r['ms'] as int));
    }
    if (byStart.isEmpty && (range.from == null || range.to == null)) return const [];

    final first = range.from != null ? bucketStart(range.from!.toLocal(), bucket) : (byStart.keys.toList()..sort()).first;
    final lastKey = range.to != null
        ? bucketStart(range.to!.toLocal().subtract(const Duration(milliseconds: 1)), bucket)
        : (byStart.keys.toList()..sort()).last;
    final points = <TimelinePoint>[];
    for (var d = first; !d.isAfter(lastKey); d = nextBucket(d, bucket)) {
      final (p, m) = byStart[d] ?? (0, 0);
      points.add(TimelinePoint(d, p, m));
    }
    return points;
  }

  /// Beginn des Abschnitts (Woche ab Montag), in Ortszeit ohne Uhrzeit.
  static DateTime bucketStart(DateTime t, TimeBucket bucket) => switch (bucket) {
        TimeBucket.day => DateTime(t.year, t.month, t.day),
        TimeBucket.week => DateTime(t.year, t.month, t.day - (t.weekday - 1)),
        TimeBucket.month => DateTime(t.year, t.month),
        TimeBucket.year => DateTime(t.year),
      };

  static DateTime nextBucket(DateTime t, TimeBucket bucket) => switch (bucket) {
        TimeBucket.day => DateTime(t.year, t.month, t.day + 1),
        TimeBucket.week => DateTime(t.year, t.month, t.day + 7),
        TimeBucket.month => DateTime(t.year, t.month + 1),
        TimeBucket.year => DateTime(t.year + 1),
      };
}
