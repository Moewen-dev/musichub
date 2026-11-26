import '../db/app_database.dart';
import '../db/synced_writer.dart';
import '../db/undo.dart';
import '../matching/match_scorer.dart';
import '../matching/match_store.dart';

/// Zwei Songs der Bibliothek, die vermutlich derselbe sind.
class DuplicatePair {
  const DuplicatePair(this.a, this.b, this.score, this.reason);

  /// Track-IDs, `a` < `b`.
  final String a;
  final String b;
  final double score;
  final String reason;
}

/// Findet doppelte Songs und führt sie zusammen (M5).
///
/// Quellen:
/// 1. Zuordnungen aus dem Abgleich (M4): Song X wurde Dienst-Track Y
///    zugeordnet, Y gehört aber zu einem anderen eigenen Song.
/// 2. Gleicher Score wie beim Abgleich (≥ 0,90) zwischen Songs desselben
///    Hauptkünstlers.
class DuplicateFinder {
  DuplicateFinder(this.db, {DateTime Function()? now})
      : _synced = SyncedWriter(db, now: now),
        undo = UndoLog(db, now: now);

  final AppDatabase db;
  final SyncedWriter _synced;
  final UndoLog undo;

  List<DuplicatePair> find() {
    final dismissed = {
      for (final r in db.raw.select('SELECT track_a, track_b FROM duplicate_dismissed WHERE deleted_at IS NULL'))
        '${r['track_a']}|${r['track_b']}',
    };
    final pairs = <String, DuplicatePair>{};
    void add(String x, String y, double score, String reason) {
      if (x == y) return;
      final (a, b) = x.compareTo(y) < 0 ? (x, y) : (y, x);
      final key = '$a|$b';
      if (dismissed.contains(key)) return;
      final existing = pairs[key];
      if (existing == null || existing.score < score) pairs[key] = DuplicatePair(a, b, score, reason);
    }

    // 1. Aus Zuordnungen.
    for (final r in db.raw.select('''
      SELECT m.track_id AS x, st.track_id AS y, m.confidence
      FROM match m
      JOIN service_track st ON st.service = m.service AND st.service_track_id = m.service_track_id
      JOIN track t1 ON t1.id = m.track_id AND t1.deleted_at IS NULL
      JOIN track t2 ON t2.id = st.track_id AND t2.deleted_at IS NULL
      WHERE m.deleted_at IS NULL AND m.status IN ('auto', 'confirmed') AND st.track_id != m.track_id
    ''')) {
      add(r['x'] as String, r['y'] as String, (r['confidence'] as num).toDouble(), 'Zuordnung beim Abgleich');
    }

    // 2. Ähnliche Songs desselben Hauptkünstlers.
    final inputs = MatchStore(db).allTrackInputs();
    final byArtist = <String, List<String>>{};
    inputs.forEach((id, m) {
      if (m.normArtists.isNotEmpty && m.normArtists.first.isNotEmpty) {
        byArtist.putIfAbsent(m.normArtists.first, () => []).add(id);
      }
    });
    for (final ids in byArtist.values) {
      for (var i = 0; i < ids.length; i++) {
        for (var j = i + 1; j < ids.length; j++) {
          final s = MatchScorer.score(inputs[ids[i]]!, inputs[ids[j]]!);
          if (s.total >= MatchScorer.autoThreshold) {
            add(ids[i], ids[j], s.total, s.isrcMatch ? 'gleiche ISRC' : 'gleicher Titel und Künstler');
          }
        }
      }
    }
    return pairs.values.toList()..sort((x, y) => y.score.compareTo(x.score));
  }

  /// „Keine Duplikate“: Paar taucht nicht mehr auf.
  void dismiss(String x, String y) {
    final (a, b) = x.compareTo(y) < 0 ? (x, y) : (y, x);
    undo.record('Als „keine Duplikate“ markiert', () {
      _synced.insert('duplicate_dismissed', {'track_a': a, 'track_b': b}, orIgnore: true);
    });
  }

  /// Vorschlag, welcher Song bleibt: der mit mehr Diensten, sonst der ältere.
  String preferredKeep(String a, String b) {
    int services(String id) =>
        db.raw.select('SELECT count(DISTINCT service) AS n FROM service_track WHERE track_id = ?', [id]).first['n'] as int;
    int created(String id) => db.raw.select('SELECT created_at FROM track WHERE id = ?', [id]).first['created_at'] as int;
    final sa = services(a), sb = services(b);
    if (sa != sb) return sa > sb ? a : b;
    return created(a) <= created(b) ? a : b;
  }

  /// Führt [removeId] in [keepId] zusammen: Dienst-Zuordnungen, Playlists,
  /// Likes, Abgleich-Ergebnisse und Wiedergaben zeigen danach auf [keepId].
  /// [removeId] wird als gelöscht markiert. Lässt sich rückgängig machen.
  void merge(String keepId, String removeId) {
    if (keepId == removeId) throw ArgumentError('Ein Song kann nicht mit sich selbst zusammengeführt werden');
    undo.record('Songs zusammengeführt', () {
      final now = _synced.nowMs;

      // Dienst-Tracks (Tabelle ohne eigene ID → Rückweg selbst merken).
      for (final r in db.raw.select(
        'SELECT service, service_track_id FROM service_track WHERE track_id = ?',
        [removeId],
      )) {
        db.undoRecorder?.raw(
          'UPDATE service_track SET track_id = ? WHERE service = ? AND service_track_id = ?',
          [removeId, r['service'], r['service_track_id']],
        );
        db.raw.execute(
          'UPDATE service_track SET track_id = ? WHERE service = ? AND service_track_id = ?',
          [keepId, r['service'], r['service_track_id']],
        );
      }

      for (final r in _live('playlist_item', 'track_id', removeId)) {
        _synced.update('playlist_item', r, {'track_id': keepId});
      }
      for (final r in _live('play_event', 'track_id', removeId)) {
        _synced.update('play_event', r, {'track_id': keepId});
      }

      // Likes: je Dienst nur einer (Unique-Index gilt auch für gelöschte).
      for (final r in db.raw.select(
        "SELECT id, service, saved_at FROM library_item WHERE entity_type = 'track' AND entity_id = ? AND deleted_at IS NULL",
        [removeId],
      )) {
        final other = db.raw.select(
          "SELECT id, saved_at, deleted_at FROM library_item WHERE entity_type = 'track' AND entity_id = ? AND service = ?",
          [keepId, r['service']],
        );
        if (other.isEmpty) {
          _synced.update('library_item', r['id'] as String, {'entity_id': keepId});
        } else {
          final o = other.first;
          final saved = o['deleted_at'] != null
              ? r['saved_at']
              : ((r['saved_at'] as int) < (o['saved_at'] as int) ? r['saved_at'] : o['saved_at']);
          _synced.update('library_item', o['id'] as String, {'saved_at': saved, 'deleted_at': null});
          _synced.update('library_item', r['id'] as String, {'deleted_at': now});
        }
      }

      // Abgleich-Ergebnisse.
      for (final r in db.raw.select(
        'SELECT id, service, service_track_id FROM match WHERE track_id = ? AND deleted_at IS NULL',
        [removeId],
      )) {
        final clash = db.raw.select(
          'SELECT 1 FROM match WHERE track_id = ? AND service = ? AND service_track_id = ?',
          [keepId, r['service'], r['service_track_id']],
        );
        _synced.update('match', r['id'] as String, clash.isEmpty ? {'track_id': keepId} : {'deleted_at': now});
      }
      // Zuordnungen auf eigene Dienst-Tracks sind jetzt überflüssig.
      for (final r in db.raw.select(
        'SELECT m.id FROM match m JOIN service_track st ON st.service = m.service '
        'AND st.service_track_id = m.service_track_id WHERE m.track_id = ? AND st.track_id = ? AND m.deleted_at IS NULL',
        [keepId, keepId],
      )) {
        _synced.update('match', r['id'] as String, {'deleted_at': now});
      }
      for (final r in db.raw.select(
        'SELECT id, service FROM match_miss WHERE track_id = ? AND deleted_at IS NULL',
        [removeId],
      )) {
        final clash = db.raw.select('SELECT 1 FROM match_miss WHERE track_id = ? AND service = ?', [keepId, r['service']]);
        _synced.update('match_miss', r['id'] as String, clash.isEmpty ? {'track_id': keepId} : {'deleted_at': now});
      }

      // Fehlende Angaben übernehmen, dann den zweiten Song entfernen.
      final k = db.raw.select('SELECT isrc, duration_ms, album_id, version FROM track WHERE id = ?', [keepId]).first;
      final x = db.raw.select('SELECT isrc, duration_ms, album_id, version FROM track WHERE id = ?', [removeId]).first;
      final fill = <String, Object?>{
        for (final c in const ['isrc', 'duration_ms', 'album_id'])
          if (k[c] == null && x[c] != null) c: x[c],
      };
      if (fill.isNotEmpty) _synced.update('track', keepId, fill);
      _synced.update('track', removeId, {'deleted_at': now});
    });
  }

  List<String> _live(String table, String column, String value) => db.raw
      .select('SELECT id FROM $table WHERE $column = ? AND deleted_at IS NULL', [value])
      .map((r) => r['id'] as String)
      .toList();
}
