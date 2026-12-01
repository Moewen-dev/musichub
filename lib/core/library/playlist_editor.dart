import '../db/app_database.dart';
import '../db/synced_writer.dart';
import '../db/undo.dart';
import 'sort_key.dart';
import '../../l10n/l10n.dart';

/// Bearbeiten eigener Playlists (M5).
///
/// Importierte Playlists (mit `origin_service`) sind Spiegel des Dienstes und
/// werden bei jedem Import überschrieben. Sie lassen sich daher nicht direkt
/// bearbeiten, sondern nur als eigene Playlist kopieren ([copyAsOwn]).
class PlaylistEditor {
  PlaylistEditor(this.db, {DateTime Function()? now})
      : _synced = SyncedWriter(db, now: now),
        undo = UndoLog(db, now: now);

  final AppDatabase db;
  final SyncedWriter _synced;

  /// Jede Bearbeitung landet hier und lässt sich rückgängig machen.
  final UndoLog undo;

  bool isEditable(String playlistId) =>
      db.raw.select(
        'SELECT 1 FROM playlist WHERE id = ? AND origin_service IS NULL AND deleted_at IS NULL',
        [playlistId],
      ).isNotEmpty;

  String create(String name, {String? description}) {
    final clean = _name(name);
    return undo.record(L10n.current.undoPlaylistCreated(clean), () => _synced.insert('playlist', {'name': clean, 'description': description}));
  }

  void rename(String playlistId, String name) {
    _requireEditable(playlistId);
    final clean = _name(name);
    undo.record(L10n.current.undoPlaylistRenamed, () => _synced.update('playlist', playlistId, {'name': clean}));
  }

  /// Löscht eine eigene Playlist (Tombstone). Die Songs bleiben in der
  /// Bibliothek.
  void delete(String playlistId) {
    _requireEditable(playlistId);
    undo.record(L10n.current.undoPlaylistDeleted, () {
      final now = _synced.nowMs;
      for (final id in _itemIds(playlistId)) {
        _synced.update('playlist_item', id, {'deleted_at': now});
      }
      _synced.update('playlist', playlistId, {'deleted_at': now});
    });
  }

  /// Eigene Kopie einer (z. B. importierten) Playlist in gleicher Reihenfolge.
  String copyAsOwn(String sourcePlaylistId, String name) => undo.record(L10n.current.undoPlaylistCopied, () {
        final id = create(name);
        final tracks = db.raw
            .select(
              'SELECT track_id FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL ORDER BY sort_key',
              [sourcePlaylistId],
            )
            .map((r) => r['track_id'] as String)
            .toList();
        _append(id, tracks);
        return id;
      });

  /// Hängt Songs ans Ende an. Gibt die neuen Eintrags-IDs zurück.
  List<String> addTracks(String playlistId, List<String> trackIds) {
    _requireEditable(playlistId);
    return undo.record(
      L10n.current.undoSongsAdded(trackIds.length),
      () => _append(playlistId, trackIds),
    );
  }

  void removeItems(String playlistId, Iterable<String> itemIds) {
    _requireEditable(playlistId);
    final ids = itemIds.toList();
    undo.record(L10n.current.undoSongsRemoved(ids.length), () {
      final now = _synced.nowMs;
      final valid = _itemIds(playlistId).toSet();
      for (final id in ids) {
        if (valid.contains(id)) _synced.update('playlist_item', id, {'deleted_at': now});
      }
    });
  }

  /// Verschiebt einen Eintrag an Position [newIndex] (0-basiert, bezogen auf
  /// die Liste **ohne** den verschobenen Eintrag). Nur dieser eine Eintrag
  /// bekommt einen neuen Sortierschlüssel.
  void move(String playlistId, String itemId, int newIndex) {
    _requireEditable(playlistId);
    final others = db.raw
        .select(
          'SELECT id, sort_key FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL AND id != ? '
          'ORDER BY sort_key, id',
          [playlistId, itemId],
        )
        .map((r) => (id: r['id'] as String, key: r['sort_key'] as String))
        .toList();
    final index = newIndex.clamp(0, others.length);
    final before = index == 0 ? null : others[index - 1].key;
    final after = index == others.length ? null : others[index].key;
    if (before != null && after != null && before == after) {
      // Gleiche Schlüssel (sollte nicht vorkommen) → Liste neu durchnummerieren.
      _renumber(playlistId, others.map((o) => o.id).toList()..insert(index, itemId));
      return;
    }
    final key = keyBetween(before, after);
    undo.record(L10n.current.undoSongMoved, () => _synced.update('playlist_item', itemId, {'sort_key': key}));
  }

  // ── Ordner ───────────────────────────────────────────────────────────────
  // Ordner sind rein lokal zum Sortieren. Auch importierte Playlists dürfen in
  // Ordner, der Import fasst `folder_id` nicht an.

  String createFolder(String name) {
    final clean = _name(name);
    return undo.record(L10n.current.undoFolderCreated(clean), () => _synced.insert('folder', {'name': clean}));
  }

  void renameFolder(String folderId, String name) {
    final clean = _name(name);
    undo.record(L10n.current.undoFolderRenamed, () => _synced.update('folder', folderId, {'name': clean}));
  }

  /// Löscht den Ordner; seine Playlists landen wieder auf oberster Ebene.
  void deleteFolder(String folderId) {
    undo.record(L10n.current.undoFolderDeleted, () {
      for (final r in db.raw.select(
        'SELECT id FROM playlist WHERE folder_id = ? AND deleted_at IS NULL',
        [folderId],
      )) {
        _synced.update('playlist', r['id'] as String, {'folder_id': null});
      }
      _synced.update('folder', folderId, {'deleted_at': _synced.nowMs});
    });
  }

  /// Verschiebt eine Playlist in [folderId] (`null` = oberste Ebene).
  void moveToFolder(String playlistId, String? folderId) {
    if (folderId != null &&
        db.raw.select('SELECT 1 FROM folder WHERE id = ? AND deleted_at IS NULL', [folderId]).isEmpty) {
      throw ArgumentError.value(folderId, 'folderId', 'Ordner existiert nicht');
    }
    undo.record(L10n.current.undoPlaylistMoved, () => _synced.update('playlist', playlistId, {'folder_id': folderId}));
  }

  List<String> _append(String playlistId, List<String> trackIds) {
    if (trackIds.isEmpty) return const [];
    final last = db.raw.select(
      'SELECT max(sort_key) AS k FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL',
      [playlistId],
    ).first['k'] as String?;
    final keys = keysBetween(last, null, trackIds.length);
    final now = _synced.nowMs;
    return [
      for (var i = 0; i < trackIds.length; i++)
        _synced.insert('playlist_item', {
          'playlist_id': playlistId,
          'track_id': trackIds[i],
          'sort_key': keys[i],
          'added_at': now,
        }),
    ];
  }

  void _renumber(String playlistId, List<String> orderedItemIds) {
    db.transaction(() {
      for (var i = 0; i < orderedItemIds.length; i++) {
        _synced.update('playlist_item', orderedItemIds[i], {'sort_key': sortKeyForIndex(i)});
      }
    });
  }

  List<String> _itemIds(String playlistId) => db.raw
      .select('SELECT id FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL', [playlistId])
      .map((r) => r['id'] as String)
      .toList();

  void _requireEditable(String playlistId) {
    if (!isEditable(playlistId)) {
      throw StateError('Playlist $playlistId ist importiert oder gelöscht und kann nicht bearbeitet werden');
    }
  }

  static String _name(String name) {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError.value(name, 'name', 'darf nicht leer sein');
    return clean;
  }
}
