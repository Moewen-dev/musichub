import '../../core/db/app_database.dart';
import '../../core/history/history_store.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/log/app_logger.dart';
import 'lastfm_api.dart';
import '../../l10n/l10n.dart';

/// Importiert Scrobbles aus Last.fm (Pflichtenheft 3.3a).
///
/// - Erster Lauf: alle Seiten à 200, danach nur Neues (`from` = letzter
///   Scrobble + 1 s).
/// - `to` wird beim Start festgehalten, damit neue Scrobbles während des
///   Imports die Seiten nicht verschieben.
/// - Checkpoint nach jeder Seite: Ein Abbruch setzt an derselben Seite fort.
class LastfmImporter {
  LastfmImporter({required this.db, required this.api, required this.user, AppLogger? logger, DateTime Function()? now})
      : _logger = logger ?? AppLogger.silent,
        _now = now ?? DateTime.now;

  static const jobType = 'lastfm.import';

  /// Neuester importierter Scrobble (ms seit Epoch), in `meta`.
  static const lastTsKey = 'lastfm.last_ts';

  final AppDatabase db;
  final LastfmApi api;
  final String user;
  final AppLogger _logger;
  final DateTime Function() _now;

  Future<void> run(JobContext ctx) async {
    final resume = ctx.resumeState ?? const {};
    final stored = int.tryParse(db.getMeta(lastTsKey) ?? '');
    final to = (resume['to'] as int?) ?? _now().millisecondsSinceEpoch ~/ 1000 * 1000;
    final from = (resume['from'] as int?) ?? (stored == null ? null : stored ~/ 1000 * 1000 + 1000);
    var page = (resume['page'] as int?) ?? 1;
    var newest = (resume['newest'] as int?) ?? stored ?? 0;
    var added = (resume['added'] as int?) ?? 0;

    final store = HistoryStore(db);
    final linker = TrackLinker(db);
    DateTime time(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

    ctx.progress(0.01, from == null ? L10n.current.progressLastfmAll : L10n.current.progressLastfmNew);
    var totalPages = 1;
    while (page <= totalPages) {
      ctx.throwIfCancelled();
      final result = await api.recentTracks(user, page: page, from: from == null ? null : time(from), to: time(to));
      totalPages = result.totalPages;
      added += store.insert(HistoryStore.lastfm, result.tracks, linker);
      for (final t in result.tracks) {
        if (t.ts.millisecondsSinceEpoch > newest) newest = t.ts.millisecondsSinceEpoch;
      }
      ctx.checkpoint({'to': to, 'from': ?from, 'page': page + 1, 'newest': newest, 'added': added});
      ctx.progress(
        0.02 + 0.9 * page / (totalPages == 0 ? 1 : totalPages),
        L10n.current.progressLastfmPage(page, totalPages, added),
      );
      page++;
    }

    if (newest > 0) db.setMeta(lastTsKey, '$newest');
    ctx.progress(0.95, L10n.current.progressLinking);
    final linked = store.relink(linker);
    final duplicates = store.markDuplicates();
    ctx.progress(1, L10n.current.lastfmImported);
    _logger.info('history', 'Last.fm: $added neue Scrobbles, $linked nachträglich zugeordnet, $duplicates doppelte markiert');
  }
}

/// Lädt die Dauer von Songs ohne Bibliotheks-Dauer über `track.getInfo`,
/// für die geschätzte Hörzeit. Der Zwischenspeicher ist zugleich der
/// Fortschritt: Ein abgebrochener Lauf macht beim nächsten Mal weiter.
class LastfmDurationJob {
  LastfmDurationJob({required this.db, required this.api, AppLogger? logger, DateTime Function()? now})
      : _logger = logger ?? AppLogger.silent,
        _now = now ?? DateTime.now;

  static const jobType = 'lastfm.durations';

  final AppDatabase db;
  final LastfmApi api;
  final AppLogger _logger;
  final DateTime Function() _now;

  /// Songs (häufigste zuerst), deren Dauer noch fehlt.
  List<(String, String, String)> missing() => [
        for (final r in db.raw.select('''
          SELECT e.song_key, max(e.artist) AS artist, max(e.title) AS title
            FROM play_event e
            LEFT JOIN track t ON t.id = e.track_id
            LEFT JOIN lastfm_track_info i ON i.song_key = e.song_key
           WHERE e.source = '${HistoryStore.lastfm}' AND e.deleted_at IS NULL AND e.duplicate_of IS NULL
             AND e.song_key IS NOT NULL AND t.duration_ms IS NULL AND i.song_key IS NULL
           GROUP BY e.song_key ORDER BY count(*) DESC'''))
          (r['song_key'] as String, r['artist'] as String, r['title'] as String),
      ];

  Future<void> run(JobContext ctx) async {
    final todo = missing();
    var found = 0;
    for (var i = 0; i < todo.length; i++) {
      ctx.throwIfCancelled();
      final (key, artist, title) = todo[i];
      final ms = await api.trackDurationMs(artist, title);
      if (ms != null) found++;
      db.raw.execute(
        'INSERT OR REPLACE INTO lastfm_track_info (song_key, duration_ms, fetched_at) VALUES (?, ?, ?)',
        [key, ms, _now().millisecondsSinceEpoch],
      );
      ctx.progress((i + 1) / todo.length, L10n.current.progressDurations(i + 1, todo.length));
    }
    ctx.progress(1, L10n.current.durationsLoaded);
    _logger.info('history', 'Last.fm-Dauer: ${todo.length} Songs abgefragt, $found gefunden');
  }
}
