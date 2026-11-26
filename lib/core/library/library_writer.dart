import 'dart:convert';

import '../db/app_database.dart';
import '../model/remote.dart';
import 'sort_key.dart';

/// Ergebnis von [LibraryWriter.upsertPlaylist].
class PlaylistUpsert {
  const PlaylistUpsert(this.id, {required this.created, required this.contentChanged});
  final String id;
  final bool created;

  /// `true`, wenn die Inhalte neu geladen werden müssen (neu oder anderer
  /// Snapshot).
  final bool contentChanged;
}

/// Übernimmt Daten aus Diensten in die eigene Bibliothek.
///
/// - Derselbe Dienst-Track wird nie doppelt angelegt.
/// - Gleiche ISRC aus einem anderen Dienst → derselbe Song (Match „isrc“).
/// - Künstler ohne Dienst-ID werden über den Namen zugeordnet.
/// - Alle Änderungen an synchronisierbaren Tabellen landen im `change_log`.
///
/// Aufrufer sollten große Mengen in [AppDatabase.transaction] bündeln.
class LibraryWriter {
  LibraryWriter(this.db, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _now;

  int get _ms => _now().millisecondsSinceEpoch;

  // ── Tracks ───────────────────────────────────────────────────────────────

  /// Eigene Track-ID zu einem bereits importierten Dienst-Track, sonst `null`.
  /// Erlaubt Importern, Details nur für unbekannte Tracks nachzuladen.
  String? knownTrackId(String service, String serviceTrackId) => _single(
        'SELECT track_id FROM service_track WHERE service = ? AND service_track_id = ?',
        [service, serviceTrackId],
      );

  /// Legt den Track an bzw. findet ihn und gibt die eigene Track-ID zurück.
  String upsertTrack(RemoteTrack t) {
    var trackId = _single(
      'SELECT track_id FROM service_track WHERE service = ? AND service_track_id = ?',
      [t.service, t.id],
    );

    if (trackId == null && t.isrc != null) {
      trackId = _single(
        'SELECT id FROM track WHERE isrc = ? AND deleted_at IS NULL ORDER BY created_at LIMIT 1',
        [t.isrc],
      );
      if (trackId != null) {
        _insertSynced('match', {
          'track_id': trackId,
          'service': t.service,
          'service_track_id': t.id,
          'method': 'isrc',
          'confidence': 1.0,
          'status': 'auto',
        }, orIgnore: true);
      }
    }

    if (trackId == null) {
      trackId = _createTrack(t);
    } else {
      _fillMissing(trackId, t);
    }

    db.raw.execute(
      'INSERT INTO service_track (service, service_track_id, track_id, isrc, title, artists, '
      'album, duration_ms, available, raw_json, fetched_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(service, service_track_id) DO UPDATE SET '
      'track_id = excluded.track_id, isrc = COALESCE(excluded.isrc, isrc), '
      'title = excluded.title, artists = excluded.artists, album = excluded.album, '
      'duration_ms = COALESCE(excluded.duration_ms, duration_ms), available = excluded.available, '
      'raw_json = COALESCE(excluded.raw_json, raw_json), fetched_at = excluded.fetched_at',
      [
        t.service, t.id, trackId, t.isrc, t.title, t.artistNames, t.album?.title,
        t.durationMs, t.available ? 1 : 0, t.rawJson, _ms,
      ],
    );
    return trackId;
  }

  String _createTrack(RemoteTrack t) {
    final albumId = t.album == null ? null : upsertAlbum(t.service, t.album!);
    final id = _insertSynced('track', {
      'title': t.title,
      'version': (t.version == null || t.version!.trim().isEmpty) ? null : t.version,
      'duration_ms': t.durationMs,
      'isrc': t.isrc,
      'album_id': albumId,
      'explicit': t.explicit ? 1 : 0,
    });
    for (var i = 0; i < t.artists.length; i++) {
      final artistId = upsertArtist(t.service, t.artists[i]);
      db.raw.execute(
        'INSERT OR IGNORE INTO track_artist (track_id, artist_id, position) VALUES (?, ?, ?)',
        [id, artistId, i],
      );
    }
    db.raw.execute(
      'INSERT INTO track_fts (track_id, title, artists, album) VALUES (?, ?, ?, ?)',
      [id, t.title, t.artistNames, t.album?.title ?? ''],
    );
    return id;
  }

  /// Ergänzt fehlende Angaben (z. B. erst Datenexport ohne ISRC, später API).
  void _fillMissing(String trackId, RemoteTrack t) {
    if (t.isrc == null && t.durationMs == null) return;
    final row = db.raw.select('SELECT isrc, duration_ms FROM track WHERE id = ?', [trackId]);
    if (row.isEmpty) return;
    final changes = <String, Object?>{};
    if (row.first['isrc'] == null && t.isrc != null) changes['isrc'] = t.isrc;
    if (row.first['duration_ms'] == null && t.durationMs != null) {
      changes['duration_ms'] = t.durationMs;
    }
    if (changes.isNotEmpty) _updateSynced('track', trackId, changes);
  }

  // ── Künstler & Alben ─────────────────────────────────────────────────────

  String upsertArtist(String service, RemoteArtist a) {
    if (a.id != null) {
      final mapped = _mapped(service, 'artist', a.id!);
      if (mapped != null) return mapped;
    }
    final id = _single(
          'SELECT id FROM artist WHERE name = ? COLLATE NOCASE AND deleted_at IS NULL '
          'ORDER BY created_at LIMIT 1',
          [a.name],
        ) ??
        _insertSynced('artist', {'name': a.name});
    if (a.id != null) _map(service, 'artist', a.id!, id);
    return id;
  }

  String upsertAlbum(String service, RemoteAlbum a) {
    final nameKey = 'name:${(a.artists.isEmpty ? '' : a.artists.first.name).toLowerCase()}'
        '|${a.title.toLowerCase()}';
    final existing = (a.id == null ? null : _mapped(service, 'album', a.id!)) ??
        _mapped(service, 'album', nameKey);
    if (existing != null) {
      if (a.id != null) _map(service, 'album', a.id!, existing);
      return existing;
    }
    final id = _insertSynced('album', {
      'title': a.title,
      'release_date': a.releaseDate,
      'artwork_url': a.artworkUrl,
    });
    _map(service, 'album', nameKey, id);
    if (a.id != null) _map(service, 'album', a.id!, id);
    return id;
  }

  // ── Playlists ────────────────────────────────────────────────────────────

  PlaylistUpsert upsertPlaylist(RemotePlaylist p) {
    final rows = db.raw.select(
      'SELECT id, origin_snapshot FROM playlist WHERE origin_service = ? AND origin_id = ?',
      [p.service, p.id],
    );
    final fields = <String, Object?>{
      'name': p.name,
      'description': p.description,
      'origin_owner': p.ownerName,
      'origin_readable': p.readable ? 1 : 0,
    };
    if (rows.isEmpty) {
      final id = _insertSynced('playlist', {
        ...fields,
        'origin_service': p.service,
        'origin_id': p.id,
        'origin_snapshot': p.snapshot,
      });
      return PlaylistUpsert(id, created: true, contentChanged: true);
    }
    final id = rows.first['id'] as String;
    final oldSnapshot = rows.first['origin_snapshot'] as String?;
    final changed = p.snapshot == null || p.snapshot != oldSnapshot;
    _updateSynced('playlist', id, {...fields, 'origin_snapshot': p.snapshot, 'deleted_at': null});
    return PlaylistUpsert(id, created: false, contentChanged: changed);
  }

  /// Ersetzt die Einträge einer Playlist durch [trackIds] (in Reihenfolge).
  void replacePlaylistItems(String playlistId, List<RemoteEntry<String>> trackIds) {
    final now = _ms;
    final old = db.raw.select(
      'SELECT id FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL',
      [playlistId],
    );
    for (final row in old) {
      _updateSynced('playlist_item', row['id'] as String, {'deleted_at': now});
    }
    for (var i = 0; i < trackIds.length; i++) {
      _insertSynced('playlist_item', {
        'playlist_id': playlistId,
        'track_id': trackIds[i].item,
        'sort_key': sortKeyForIndex(i),
        'added_at': (trackIds[i].addedAt ?? _now()).millisecondsSinceEpoch,
      });
    }
  }

  /// Markiert ein Element als „gespeichert“ (Like/Favorit) in einem Dienst.
  void markSaved(String service, String entityType, String entityId, DateTime? savedAt) {
    final existing = _single(
      'SELECT id FROM library_item WHERE entity_type = ? AND entity_id = ? AND service = ?',
      [entityType, entityId, service],
    );
    final saved = (savedAt ?? _now()).millisecondsSinceEpoch;
    if (existing == null) {
      _insertSynced('library_item', {
        'entity_type': entityType,
        'entity_id': entityId,
        'service': service,
        'saved_at': saved,
      });
    } else {
      _updateSynced('library_item', existing, {'saved_at': saved, 'deleted_at': null});
    }
  }

  /// Entfernt „gespeichert“-Markierungen, die im Dienst nicht mehr bestehen
  /// (z. B. Like zurückgenommen). [keepIds] = beim Import gesehene IDs.
  int unmarkSavedExcept(String service, String entityType, Set<String> keepIds) {
    final rows = db.raw.select(
      'SELECT id, entity_id FROM library_item WHERE service = ? AND entity_type = ? '
      'AND deleted_at IS NULL',
      [service, entityType],
    );
    var removed = 0;
    for (final r in rows) {
      if (!keepIds.contains(r['entity_id'])) {
        _updateSynced('library_item', r['id'] as String, {'deleted_at': _ms});
        removed++;
      }
    }
    return removed;
  }

  // ── Hilfen ───────────────────────────────────────────────────────────────

  String? _single(String sql, List<Object?> args) {
    final rows = db.raw.select(sql, args);
    return rows.isEmpty ? null : rows.first.values.first as String?;
  }

  String? _mapped(String service, String type, String serviceId) => _single(
        'SELECT entity_id FROM service_entity WHERE service = ? AND entity_type = ? AND service_id = ?',
        [service, type, serviceId],
      );

  void _map(String service, String type, String serviceId, String entityId) {
    db.raw.execute(
      'INSERT OR REPLACE INTO service_entity (service, entity_type, service_id, entity_id) '
      'VALUES (?, ?, ?, ?)',
      [service, type, serviceId, entityId],
    );
  }

  String _insertSynced(String table, Map<String, Object?> fields, {bool orIgnore = false}) {
    final id = db.ids.generate();
    final now = _ms;
    final hlc = db.clock.now().pack();
    final all = {...fields, 'id': id, 'created_at': now, 'updated_at': now, 'hlc': hlc};
    final columns = all.keys.join(', ');
    final marks = List.filled(all.length, '?').join(', ');
    db.raw.execute(
      'INSERT ${orIgnore ? 'OR IGNORE ' : ''}INTO $table ($columns) VALUES ($marks)',
      all.values.toList(),
    );
    if (db.raw.updatedRows > 0) {
      _log(table, id, 'insert', fields, hlc);
    }
    return id;
  }

  void _updateSynced(String table, String id, Map<String, Object?> fields) {
    final hlc = db.clock.now().pack();
    final sets = fields.keys.map((k) => '$k = ?').join(', ');
    db.raw.execute(
      'UPDATE $table SET $sets, updated_at = ?, hlc = ? WHERE id = ?',
      [...fields.values, _ms, hlc, id],
    );
    _log(table, id, fields.containsKey('deleted_at') && fields['deleted_at'] != null ? 'delete' : 'update',
        fields, hlc);
  }

  void _log(String table, String id, String op, Map<String, Object?> fields, String hlc) {
    db.raw.execute(
      'INSERT INTO change_log (entity, entity_id, op, changed_fields_json, hlc, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [table, id, op, jsonEncode(fields.keys.toList()), hlc, db.deviceId],
    );
  }
}
