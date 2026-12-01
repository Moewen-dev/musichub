import 'dart:isolate';

import '../db/app_database.dart';
import '../db/synced_writer.dart';
import '../db/undo.dart';
import '../model/remote.dart';
import 'library_writer.dart';
import '../matching/match_scorer.dart';
import '../matching/match_store.dart';
import '../../l10n/l10n.dart';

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

  /// Sucht Duplikate (blockiert; für Tests und kleine Bibliotheken).
  List<DuplicatePair> find() => _collect(fuzzyPairs(MatchStore(db).allTrackInputs()));

  /// Wie [find], aber der rechenintensive Vergleich läuft in einem eigenen
  /// Isolate, damit die Oberfläche flüssig bleibt.
  /// Mit [isolate] = false läuft alles direkt (Widget-Tests: dort laufen
  /// echte Isolates nicht in der simulierten Zeit).
  Future<List<DuplicatePair>> findInBackground({bool isolate = true}) async {
    final inputs = MatchStore(db).allTrackInputs();
    return _collect(isolate ? await Isolate.run(() => fuzzyPairs(inputs)) : fuzzyPairs(inputs));
  }

  List<DuplicatePair> _collect(List<(String, String, double, bool)> fuzzy) {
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
      add(r['x'] as String, r['y'] as String, (r['confidence'] as num).toDouble(), L10n.current.dupReasonMatch);
    }

    // 2. Ähnliche Songs desselben Hauptkünstlers.
    for (final (a, b, score, isrc) in fuzzy) {
      add(a, b, score, isrc ? L10n.current.dupReasonIsrc : L10n.current.dupReasonTitleArtist);
    }
    return pairs.values.toList()..sort((x, y) => y.score.compareTo(x.score));
  }

  /// Vergleicht alle Songs je Hauptkünstler. Reine Funktion ohne Datenbank,
  /// daher in einem Isolate lauffähig.
  static List<(String, String, double, bool)> fuzzyPairs(Map<String, MatchInput> inputs) {
    final byArtist = <String, List<String>>{};
    inputs.forEach((id, m) {
      if (m.normArtists.isNotEmpty && m.normArtists.first.isNotEmpty) {
        byArtist.putIfAbsent(m.normArtists.first, () => []).add(id);
      }
    });
    final result = <(String, String, double, bool)>[];
    for (final ids in byArtist.values) {
      for (var i = 0; i < ids.length; i++) {
        for (var j = i + 1; j < ids.length; j++) {
          final s = MatchScorer.score(inputs[ids[i]]!, inputs[ids[j]]!);
          if (s.total >= MatchScorer.autoThreshold) result.add((ids[i], ids[j], s.total, s.isrcMatch));
        }
      }
    }
    return result;
  }

  /// „Keine Duplikate“: Paar taucht nicht mehr auf.
  void dismiss(String x, String y) {
    final (a, b) = x.compareTo(y) < 0 ? (x, y) : (y, x);
    undo.record(L10n.current.markedNoDuplicates, () {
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
    undo.record(L10n.current.undoSongsMerged, () {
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

  /// Dienst-Fassungen eines Songs (zum Aufteilen).
  List<ServiceVersion> versionsOf(String trackId) => [
        for (final r in db.raw.select(
          'SELECT service, service_track_id, title, version, artists, album, duration_ms FROM service_track '
          'WHERE track_id = ? ORDER BY service, service_track_id',
          [trackId],
        ))
          ServiceVersion(
            r['service'] as String,
            r['service_track_id'] as String,
            r['version'] == null ? r['title'] as String : '${r['title']} (${r['version']})',
            r['artists'] as String,
            r['album'] as String?,
            r['duration_ms'] as int?,
          ),
      ];

  /// Trennt eine Dienst-Fassung als eigenen Song ab (Gegenstück zu [merge],
  /// auch lange nach dem Zusammenführen). Mit ihr wandern Likes dieses
  /// Dienstes und Einträge in importierten Playlists dieses Dienstes. Das
  /// Paar wird als „keine Duplikate“ markiert. Gibt die neue Track-ID zurück.
  String split(String trackId, String service, String serviceTrackId) {
    final versions = versionsOf(trackId);
    if (versions.length < 2) throw StateError('Song hat nur eine Fassung, nichts zu trennen');
    final v = versions.firstWhere(
      (x) => x.service == service && x.serviceTrackId == serviceTrackId,
      orElse: () => throw ArgumentError('Fassung $service/$serviceTrackId gehört nicht zu diesem Song'),
    );
    return undo.record(L10n.current.undoSongSplit, () {
      final raw = db.raw.select(
        'SELECT isrc, version FROM service_track WHERE service = ? AND service_track_id = ?',
        [service, serviceTrackId],
      ).first;
      final newId = LibraryWriter(db).createTrack(RemoteTrack(
        service: service,
        id: serviceTrackId,
        title: db.raw.select('SELECT title FROM service_track WHERE service = ? AND service_track_id = ?',
            [service, serviceTrackId]).first['title'] as String,
        version: raw['version'] as String?,
        artists: [for (final a in v.artists.split(', ')) RemoteArtist(name: a)],
        album: v.album == null ? null : RemoteAlbum(title: v.album!),
        durationMs: v.durationMs,
        isrc: raw['isrc'] as String?,
      ));
      db.undoRecorder?.raw('DELETE FROM track_fts WHERE track_id = ?', [newId]);
      db.undoRecorder?.raw(
        'UPDATE service_track SET track_id = ? WHERE service = ? AND service_track_id = ?',
        [trackId, service, serviceTrackId],
      );
      db.raw.execute(
        'UPDATE service_track SET track_id = ? WHERE service = ? AND service_track_id = ?',
        [newId, service, serviceTrackId],
      );

      // Hat der alte Song keine Fassung dieses Dienstes mehr, gehören Likes
      // und importierte Playlists dieses Dienstes zum neuen Song.
      final stillHasService = db.raw.select(
        'SELECT 1 FROM service_track WHERE track_id = ? AND service = ?',
        [trackId, service],
      ).isNotEmpty;
      if (!stillHasService) {
        for (final r in db.raw.select(
          "SELECT id FROM library_item WHERE entity_type = 'track' AND entity_id = ? AND service = ? AND deleted_at IS NULL",
          [trackId, service],
        )) {
          _synced.update('library_item', r['id'] as String, {'entity_id': newId});
        }
        for (final r in db.raw.select(
          'SELECT i.id FROM playlist_item i JOIN playlist p ON p.id = i.playlist_id '
          'WHERE i.track_id = ? AND i.deleted_at IS NULL AND p.origin_service = ?',
          [trackId, service],
        )) {
          _synced.update('playlist_item', r['id'] as String, {'track_id': newId});
        }
      }
      final (a, b) = trackId.compareTo(newId) < 0 ? (trackId, newId) : (newId, trackId);
      _synced.insert('duplicate_dismissed', {'track_a': a, 'track_b': b}, orIgnore: true);
      return newId;
    });
  }

  List<String> _live(String table, String column, String value) => db.raw
      .select('SELECT id FROM $table WHERE $column = ? AND deleted_at IS NULL', [value])
      .map((r) => r['id'] as String)
      .toList();
}

/// Eine Dienst-Fassung eines Songs (Zeile in `service_track`).
class ServiceVersion {
  const ServiceVersion(this.service, this.serviceTrackId, this.title, this.artists, this.album, this.durationMs);
  final String service;
  final String serviceTrackId;
  final String title;
  final String artists;
  final String? album;
  final int? durationMs;
}
