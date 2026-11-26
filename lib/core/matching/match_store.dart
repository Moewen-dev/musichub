import '../db/app_database.dart';
import '../db/synced_writer.dart';
import '../library/library_writer.dart';
import '../model/remote.dart';
import 'match_scorer.dart';

/// Ein Kandidat im Zieldienst mit Score.
class ScoredCandidate {
  const ScoredCandidate(this.serviceTrackId, this.input, this.score, {this.remote});

  final String serviceTrackId;
  final MatchInput input;
  final MatchScore score;

  /// Gesetzt, wenn der Kandidat aus einer Suche im Dienst stammt und noch
  /// nicht in `service_track` steht.
  final RemoteTrack? remote;
}

/// Ein unsicherer Fall für die Prüfliste.
class ReviewItem {
  const ReviewItem(this.trackId, this.service, this.source, this.candidates);

  final String trackId;
  final String service;
  final MatchInput source;
  final List<ReviewCandidate> candidates;

  double get bestConfidence => candidates.isEmpty ? 0 : candidates.first.confidence;
}

class ReviewCandidate {
  const ReviewCandidate(this.serviceTrackId, this.input, this.confidence);

  final String serviceTrackId;
  final MatchInput input;
  final double confidence;
}

/// Zählerstände je Zieldienst.
class MatchStats {
  const MatchStats({
    required this.direct,
    required this.auto,
    required this.confirmed,
    required this.review,
    required this.missing,
    required this.pending,
  });

  /// Songs, die direkt aus diesem Dienst stammen.
  final int direct;
  final int auto;
  final int confirmed;

  /// Songs (nicht Kandidaten) in der Prüfliste.
  final int review;

  /// Nicht gefunden oder „gibt es nicht“.
  final int missing;

  /// Noch nicht abgeglichen.
  final int pending;
}

/// Datenbankzugriff der Matching-Engine: Tracks laden, lokale Kandidaten,
/// Ergebnisse und Entscheidungen speichern.
class MatchStore {
  MatchStore(this.db, {DateTime Function()? now})
      : _synced = SyncedWriter(db, now: now),
        _writer = LibraryWriter(db, now: now);

  final AppDatabase db;
  final SyncedWriter _synced;
  final LibraryWriter _writer;

  /// Trennzeichen für `group_concat` (kommt in Namen nicht vor).
  static const _sep = '\u001f';

  static const _artistsOfTrack =
      "(SELECT group_concat(name, char(31)) FROM (SELECT a.name FROM track_artist ta "
      'JOIN artist a ON a.id = ta.artist_id WHERE ta.track_id = t.id ORDER BY ta.position))';

  // ── Lesen ────────────────────────────────────────────────────────────────

  MatchInput? trackInput(String trackId) {
    final rows = db.raw.select(
      'SELECT t.title, t.version, t.duration_ms, t.isrc, al.title AS album, $_artistsOfTrack AS artists '
      'FROM track t LEFT JOIN album al ON al.id = t.album_id WHERE t.id = ?',
      [trackId],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return MatchInput(
      title: r['title'] as String,
      version: r['version'] as String?,
      artists: _split(r['artists'] as String?),
      durationMs: r['duration_ms'] as int?,
      album: r['album'] as String?,
      isrc: r['isrc'] as String?,
    );
  }

  /// Alle Songs der Bibliothek als Vergleichsdaten (für den Duplikat-Finder).
  Map<String, MatchInput> allTrackInputs() => {
        for (final r in db.raw.select(
          'SELECT t.id, t.title, t.version, t.duration_ms, t.isrc, al.title AS album, $_artistsOfTrack AS artists '
          'FROM track t LEFT JOIN album al ON al.id = t.album_id WHERE t.deleted_at IS NULL',
        ))
          r['id'] as String: MatchInput(
            title: r['title'] as String,
            version: r['version'] as String?,
            artists: _split(r['artists'] as String?),
            durationMs: r['duration_ms'] as int?,
            album: r['album'] as String?,
            isrc: r['isrc'] as String?,
          ),
      };

  static const _pendingWhere = '''
t.deleted_at IS NULL
AND NOT EXISTS (SELECT 1 FROM service_track st WHERE st.track_id = t.id AND st.service = ?1)
AND NOT EXISTS (SELECT 1 FROM match m WHERE m.track_id = t.id AND m.service = ?1
                AND m.deleted_at IS NULL AND m.status != 'rejected')
AND NOT EXISTS (SELECT 1 FROM match_miss mm WHERE mm.track_id = t.id AND mm.service = ?1
                AND mm.deleted_at IS NULL AND (mm.reason = 'confirmed_missing' OR ?2 = 0))''';

  /// Tracks ohne Zuordnung zu [service], sortiert nach ID (für Checkpoints).
  /// Mit [retryNotFound] kommen auch früher nicht gefundene wieder dran.
  List<String> pendingTrackIds(String service, {String after = '', int limit = 500, bool retryNotFound = false}) =>
      db.raw
          .select(
            'SELECT t.id FROM track t WHERE $_pendingWhere AND t.id > ?3 ORDER BY t.id LIMIT ?4',
            [service, retryNotFound ? 1 : 0, after, limit],
          )
          .map((r) => r['id'] as String)
          .toList();

  int pendingCount(String service, {bool retryNotFound = false}) => db.raw.select(
        'SELECT count(*) AS n FROM track t WHERE $_pendingWhere',
        [service, retryNotFound ? 1 : 0],
      ).first['n'] as int;

  /// Alle bekannten Tracks des Zieldienstes als Kandidaten (Vorfilter im
  /// Speicher nach Künstler und ISRC).
  LocalCandidateIndex localCandidates(String service) {
    final rows = db.raw.select(
      'SELECT st.service_track_id, st.track_id, st.title, st.version, st.artists, st.album, '
      'st.duration_ms, st.isrc, $_artistsOfTrack AS track_artists '
      'FROM service_track st LEFT JOIN track t ON t.id = st.track_id WHERE st.service = ?',
      [service],
    );
    final index = LocalCandidateIndex();
    for (final r in rows) {
      final trackArtists = r['track_artists'] as String?;
      index.add(
        r['service_track_id'] as String,
        r['track_id'] as String?,
        MatchInput(
          title: r['title'] as String,
          version: r['version'] as String?,
          artists: trackArtists != null ? _split(trackArtists) : (r['artists'] as String).split(', '),
          durationMs: r['duration_ms'] as int?,
          album: r['album'] as String?,
          isrc: r['isrc'] as String?,
        ),
      );
    }
    return index;
  }

  /// Zuordnung eines eigenen Tracks zu einer Dienst-ID (für den Sync, M6):
  /// eigener Dienst-Track → bestätigt → automatisch (höchste Konfidenz).
  String? resolve(String trackId, String service) {
    final own = db.raw.select(
      'SELECT service_track_id FROM service_track WHERE track_id = ? AND service = ? LIMIT 1',
      [trackId, service],
    );
    if (own.isNotEmpty) return own.first['service_track_id'] as String;
    final m = db.raw.select(
      "SELECT service_track_id FROM match WHERE track_id = ? AND service = ? AND deleted_at IS NULL "
      "AND status IN ('confirmed', 'auto') ORDER BY status = 'confirmed' DESC, confidence DESC LIMIT 1",
      [trackId, service],
    );
    return m.isEmpty ? null : m.first['service_track_id'] as String;
  }

  List<ReviewItem> reviewItems({String? service, int limit = 500}) {
    final rows = db.raw.select(
      'SELECT m.track_id, m.service, m.service_track_id, m.confidence, st.title, st.version, st.artists, '
      'st.album, st.duration_ms, st.isrc FROM match m '
      'JOIN service_track st ON st.service = m.service AND st.service_track_id = m.service_track_id '
      "WHERE m.status = 'review' AND m.deleted_at IS NULL ${service == null ? '' : 'AND m.service = ?'} "
      'ORDER BY m.track_id, m.service, m.confidence DESC',
      [?service],
    );
    final items = <(String, String), List<ReviewCandidate>>{};
    for (final r in rows) {
      items.putIfAbsent((r['track_id'] as String, r['service'] as String), () => []).add(ReviewCandidate(
            r['service_track_id'] as String,
            MatchInput(
              title: r['title'] as String,
              version: r['version'] as String?,
              artists: (r['artists'] as String).split(', '),
              durationMs: r['duration_ms'] as int?,
              album: r['album'] as String?,
              isrc: r['isrc'] as String?,
            ),
            (r['confidence'] as num).toDouble(),
          ));
    }
    final result = <ReviewItem>[];
    for (final MapEntry(key: (trackId, svc), value: candidates) in items.entries) {
      final source = trackInput(trackId);
      if (source != null) result.add(ReviewItem(trackId, svc, source, candidates));
    }
    result.sort((a, b) => b.bestConfidence.compareTo(a.bestConfidence));
    return result.take(limit).toList();
  }

  MatchStats stats(String service) {
    int count(String sql, [List<Object?> args = const []]) => db.raw.select(sql, args).first.values.first as int;
    return MatchStats(
      direct: count(
        'SELECT count(DISTINCT st.track_id) FROM service_track st JOIN track t ON t.id = st.track_id '
        'WHERE st.service = ? AND t.deleted_at IS NULL',
        [service],
      ),
      auto: count(
        "SELECT count(DISTINCT m.track_id) FROM match m JOIN track t ON t.id = m.track_id "
        "WHERE m.service = ? AND m.status = 'auto' AND m.deleted_at IS NULL AND t.deleted_at IS NULL",
        [service],
      ),
      confirmed: count(
        "SELECT count(DISTINCT m.track_id) FROM match m JOIN track t ON t.id = m.track_id "
        "WHERE m.service = ? AND m.status = 'confirmed' AND m.deleted_at IS NULL AND t.deleted_at IS NULL",
        [service],
      ),
      review: count(
        "SELECT count(DISTINCT m.track_id) FROM match m JOIN track t ON t.id = m.track_id "
        "WHERE m.service = ? AND m.status = 'review' AND m.deleted_at IS NULL AND t.deleted_at IS NULL",
        [service],
      ),
      missing: count('SELECT count(*) FROM match_miss WHERE service = ? AND deleted_at IS NULL', [service]),
      pending: pendingCount(service),
    );
  }

  // ── Schreiben ────────────────────────────────────────────────────────────

  /// Speichert das Ergebnis eines Abgleichs. Bei [MatchDecision.auto] nur
  /// der beste Kandidat, bei [MatchDecision.review] bis zu [maxReview].
  void saveResult(
    String trackId,
    String service,
    List<ScoredCandidate> ranked,
    MatchDecision decision, {
    int maxReview = 3,
  }) {
    db.transaction(() {
      if (decision == MatchDecision.none || ranked.isEmpty) {
        _setMiss(trackId, service, 'not_found');
        return;
      }
      final chosen = decision == MatchDecision.auto
          ? ranked.take(1)
          : ranked.where((c) => c.score.total >= MatchScorer.reviewThreshold).take(maxReview);
      for (final c in chosen) {
        if (c.remote != null) _writer.rememberServiceTrack(c.remote!);
        _synced.insert('match', {
          'track_id': trackId,
          'service': service,
          'service_track_id': c.serviceTrackId,
          'method': c.score.isrcMatch ? 'isrc' : 'fuzzy',
          'confidence': double.parse(c.score.total.toStringAsFixed(4)),
          'status': decision == MatchDecision.auto ? 'auto' : 'review',
        }, orIgnore: true);
      }
      _clearMiss(trackId, service);
    });
  }

  /// Nutzer bestätigt [serviceTrackId]; alle anderen Kandidaten werden
  /// verworfen. Manuelle Entscheidungen überschreibt der Abgleich nie.
  void confirm(String trackId, String service, String serviceTrackId) {
    db.transaction(() {
      var found = false;
      for (final r in _matchRows(trackId, service)) {
        final chosen = r.serviceTrackId == serviceTrackId;
        found |= chosen;
        _synced.update('match', r.id, {'status': chosen ? 'confirmed' : 'rejected'});
      }
      if (!found) {
        _synced.insert('match', {
          'track_id': trackId,
          'service': service,
          'service_track_id': serviceTrackId,
          'method': 'manual',
          'confidence': 1.0,
          'status': 'confirmed',
        });
      }
      _clearMiss(trackId, service);
    });
  }

  /// „Gibt es in diesem Dienst nicht“.
  void markMissing(String trackId, String service) {
    db.transaction(() {
      for (final r in _matchRows(trackId, service)) {
        _synced.update('match', r.id, {'status': 'rejected'});
      }
      _setMiss(trackId, service, 'confirmed_missing');
    });
  }

  List<({String id, String serviceTrackId})> _matchRows(String trackId, String service) => [
        for (final r in db.raw.select(
          'SELECT id, service_track_id FROM match WHERE track_id = ? AND service = ? AND deleted_at IS NULL',
          [trackId, service],
        ))
          (id: r['id'] as String, serviceTrackId: r['service_track_id'] as String),
      ];

  void _setMiss(String trackId, String service, String reason) {
    final rows = db.raw.select(
      'SELECT id, reason, deleted_at FROM match_miss WHERE track_id = ? AND service = ?',
      [trackId, service],
    );
    if (rows.isEmpty) {
      _synced.insert('match_miss', {'track_id': trackId, 'service': service, 'reason': reason});
      return;
    }
    final r = rows.first;
    // „gibt es nicht“ vom Nutzer wird nicht durch „nicht gefunden“ ersetzt.
    if (r['deleted_at'] == null && r['reason'] == 'confirmed_missing' && reason == 'not_found') return;
    _synced.update('match_miss', r['id'] as String, {'reason': reason, 'deleted_at': null});
  }

  void _clearMiss(String trackId, String service) {
    final rows = db.raw.select(
      'SELECT id FROM match_miss WHERE track_id = ? AND service = ? AND deleted_at IS NULL',
      [trackId, service],
    );
    for (final r in rows) {
      _synced.update('match_miss', r['id'] as String, {'deleted_at': _synced.nowMs});
    }
  }

  static List<String> _split(String? joined) =>
      joined == null || joined.isEmpty ? const [] : joined.split(_sep);
}

/// Kandidaten aus der eigenen Datenbank, nach Künstler und ISRC indiziert.
class LocalCandidateIndex {
  final _byArtist = <String, List<_Entry>>{};
  final _byIsrc = <String, List<_Entry>>{};
  int _size = 0;

  int get length => _size;

  void add(String serviceTrackId, String? trackId, MatchInput input) {
    final e = _Entry(serviceTrackId, trackId, input);
    _size++;
    for (final a in input.normArtists.toSet()) {
      if (a.isNotEmpty) _byArtist.putIfAbsent(a, () => []).add(e);
    }
    if (input.isrc != null) _byIsrc.putIfAbsent(input.isrc!, () => []).add(e);
  }

  /// Bewertete Kandidaten für [source], bester zuerst. Vorfilter: gleicher
  /// (normalisierter) Künstler oder gleiche ISRC, Dauer höchstens 30 s
  /// daneben. Tracks von [excludeTrackId] selbst werden übersprungen.
  List<ScoredCandidate> find(MatchInput source, {String? excludeTrackId}) {
    final seen = <String>{};
    final result = <ScoredCandidate>[];
    void consider(_Entry e) {
      if (!seen.add(e.serviceTrackId)) return;
      if (excludeTrackId != null && e.trackId == excludeTrackId) return;
      final a = source.durationMs, b = e.input.durationMs;
      if (a != null && b != null && (a - b).abs() > 30000 && source.isrc != e.input.isrc) return;
      result.add(ScoredCandidate(e.serviceTrackId, e.input, MatchScorer.score(source, e.input)));
    }

    if (source.isrc != null) _byIsrc[source.isrc!]?.forEach(consider);
    for (final a in source.normArtists) {
      _byArtist[a]?.forEach(consider);
    }
    rankCandidates(result);
    return result;
  }
}

/// Sortiert absteigend nach Score; bei Gleichstand gewinnt die kleinere
/// Dauer-Abweichung (z. B. mehrere ISRC-Treffer: Original vor Compilation).
void rankCandidates(List<ScoredCandidate> list) {
  list.sort((x, y) {
    final byScore = y.score.total.compareTo(x.score.total);
    if (byScore != 0) return byScore;
    final dx = x.score.duration ?? 0, dy = y.score.duration ?? 0;
    if (dx != dy) return dy.compareTo(dx);
    return (y.score.album ?? 0).compareTo(x.score.album ?? 0);
  });
}

class _Entry {
  const _Entry(this.serviceTrackId, this.trackId, this.input);
  final String serviceTrackId;
  final String? trackId;
  final MatchInput input;
}
