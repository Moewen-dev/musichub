import '../db/app_database.dart';
import '../db/synced_writer.dart';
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
  LibraryWriter(this.db, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        _synced = SyncedWriter(db, now: now);

  final AppDatabase db;
  final DateTime Function() _now;
  final SyncedWriter _synced;

  int get _ms => _now().millisecondsSinceEpoch;

  // ── Tracks ───────────────────────────────────────────────────────────────

  /// Eigene Track-ID zu einem bereits importierten Dienst-Track, sonst `null`.
  /// Erlaubt Importern, Details nur für unbekannte Tracks nachzuladen.
  /// Tracks mit unbekanntem Künstler gelten als unbekannt, damit ein neuer
  /// Import sie repariert.
  String? knownTrackId(String service, String serviceTrackId) => _single(
        'SELECT st.track_id FROM service_track st JOIN track t ON t.id = st.track_id '
        'WHERE st.service = ? AND st.service_track_id = ? AND t.deleted_at IS NULL '
        'AND NOT EXISTS (SELECT 1 FROM track_artist ta JOIN artist a ON a.id = ta.artist_id '
        'WHERE ta.track_id = st.track_id AND a.name = ?)',
        [service, serviceTrackId, unknownArtist],
      );

  /// Platzhalter, wenn ein Dienst den Künstlernamen nicht liefert.
  static const unknownArtist = '?';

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
      _repairArtists(trackId, t);
      // Früher entfernt (z. B. nur in einem Radio), jetzt wieder gebraucht.
      if (_single('SELECT id FROM track WHERE id = ? AND deleted_at IS NOT NULL', [trackId]) != null) {
        _updateSynced('track', trackId, {'deleted_at': null});
      }
    }

    db.raw.execute(
      'INSERT INTO service_track (service, service_track_id, track_id, isrc, title, version, artists, '
      'album, duration_ms, available, raw_json, fetched_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(service, service_track_id) DO UPDATE SET '
      'track_id = excluded.track_id, isrc = COALESCE(excluded.isrc, isrc), '
      'title = excluded.title, version = COALESCE(excluded.version, version), '
      'artists = excluded.artists, album = excluded.album, '
      'duration_ms = COALESCE(excluded.duration_ms, duration_ms), available = excluded.available, '
      'raw_json = COALESCE(excluded.raw_json, raw_json), fetched_at = excluded.fetched_at',
      [
        t.service, t.id, trackId, t.isrc, t.title, _blankToNull(t.version), t.artistNames, t.album?.title,
        t.durationMs, t.available ? 1 : 0, t.rawJson, _ms,
      ],
    );
    return trackId;
  }

  /// Merkt sich einen Track aus einem Dienst, ohne ihn in die Bibliothek
  /// aufzunehmen (`track_id` bleibt leer), z. B. Suchtreffer beim Matching.
  /// Bereits bekannte Dienst-Tracks bleiben unverändert.
  void rememberServiceTrack(RemoteTrack t) {
    db.raw.execute(
      'INSERT OR IGNORE INTO service_track (service, service_track_id, track_id, isrc, title, version, '
      'artists, album, duration_ms, available, raw_json, fetched_at) '
      'VALUES (?, ?, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        t.service, t.id, t.isrc, t.title, _blankToNull(t.version), t.artistNames, t.album?.title,
        t.durationMs, t.available ? 1 : 0, t.rawJson, _ms,
      ],
    );
  }

  static String? _blankToNull(String? s) => s == null || s.trim().isEmpty ? null : s;

  /// Legt immer einen neuen Song an (ohne Dienst-Zuordnung), z. B. beim
  /// Aufteilen eines zusammengeführten Songs.
  String createTrack(RemoteTrack t) => _createTrack(t);

  String _createTrack(RemoteTrack t) {
    final albumId = t.album == null ? null : upsertAlbum(t.service, t.album!);
    final id = _insertSynced('track', {
      'title': t.title,
      'version': _blankToNull(t.version),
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

  /// Ersetzt die Künstler eines Tracks, wenn bisher einer unbekannt („?“)
  /// war und der Dienst jetzt alle Namen liefert.
  void _repairArtists(String trackId, RemoteTrack t) {
    if (t.artists.isEmpty || t.artists.any((a) => a.name == unknownArtist)) return;
    final broken = db.raw.select(
      'SELECT 1 FROM track_artist ta JOIN artist a ON a.id = ta.artist_id WHERE ta.track_id = ? AND a.name = ?',
      [trackId, unknownArtist],
    );
    if (broken.isEmpty) return;
    db.raw.execute('DELETE FROM track_artist WHERE track_id = ?', [trackId]);
    for (var i = 0; i < t.artists.length; i++) {
      db.raw.execute(
        'INSERT OR IGNORE INTO track_artist (track_id, artist_id, position) VALUES (?, ?, ?)',
        [trackId, upsertArtist(t.service, t.artists[i]), i],
      );
    }
    db.raw.execute('UPDATE track_fts SET artists = ? WHERE track_id = ?', [t.artistNames, trackId]);
  }

  // ── Künstler & Alben ─────────────────────────────────────────────────────

  String upsertArtist(String service, RemoteArtist a) {
    if (a.id != null) {
      final mapped = _mapped(service, 'artist', a.id!);
      // Früher als „?“ angelegt, jetzt mit Namen → neu zuordnen.
      final stale = mapped != null &&
          a.name != unknownArtist &&
          _single('SELECT name FROM artist WHERE id = ?', [mapped]) == unknownArtist;
      if (mapped != null && !stale) return mapped;
    }
    // Unbekannte Künstler nie über den Namen zusammenlegen.
    if (a.name == unknownArtist) {
      final id = _insertSynced('artist', {'name': a.name});
      if (a.id != null) _map(service, 'artist', a.id!, id);
      return id;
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

  /// Importierte Playlists von [service], die nicht in [keepOriginIds]
  /// stehen (z. B. aus der Sammlung entfernt oder Radio/Mix).
  List<String> stalePlaylists(String service, Set<String> keepOriginIds) => [
        for (final r in db.raw.select(
          'SELECT id, origin_id FROM playlist WHERE origin_service = ? AND deleted_at IS NULL',
          [service],
        ))
          if (!keepOriginIds.contains(r['origin_id'])) r['id'] as String,
      ];

  /// Entfernt Playlists (Tombstone) und danach alle Songs, die dadurch
  /// nirgends mehr vorkommen: nicht gespeichert, in keiner anderen Playlist.
  /// Gibt die Zahl der entfernten Songs zurück.
  int removePlaylists(List<String> playlistIds) {
    final now = _ms;
    final candidates = <String>{};
    for (final id in playlistIds) {
      for (final r in db.raw.select(
        'SELECT id, track_id FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL',
        [id],
      )) {
        candidates.add(r['track_id'] as String);
        _updateSynced('playlist_item', r['id'] as String, {'deleted_at': now});
      }
      _updateSynced('playlist', id, {'deleted_at': now});
    }
    var removed = 0;
    for (final trackId in candidates) {
      final used = db.raw.select(
        'SELECT 1 FROM library_item WHERE entity_type = ? AND entity_id = ? AND deleted_at IS NULL '
        'UNION ALL SELECT 1 FROM playlist_item i JOIN playlist p ON p.id = i.playlist_id '
        'WHERE i.track_id = ? AND i.deleted_at IS NULL AND p.deleted_at IS NULL LIMIT 1',
        ['track', trackId, trackId],
      );
      if (used.isEmpty) {
        _updateSynced('track', trackId, {'deleted_at': now});
        removed++;
      }
    }
    return removed;
  }

  /// `true`, wenn die Playlist Songs mit unbekanntem Künstler enthält und
  /// deshalb neu geladen werden sollte, auch bei unverändertem Snapshot.
  bool playlistNeedsRepair(String playlistId) => db.raw.select(
        'SELECT 1 FROM playlist_item i JOIN track_artist ta ON ta.track_id = i.track_id '
        'JOIN artist a ON a.id = ta.artist_id WHERE i.playlist_id = ? AND i.deleted_at IS NULL '
        'AND a.name = ? LIMIT 1',
        [playlistId, unknownArtist],
      ).isNotEmpty;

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

  String _insertSynced(String table, Map<String, Object?> fields, {bool orIgnore = false}) =>
      _synced.insert(table, fields, orIgnore: orIgnore);

  void _updateSynced(String table, String id, Map<String, Object?> fields) => _synced.update(table, id, fields);
}
