import '../db/app_database.dart';

enum LibrarySort { title, artist, album, duration, added }

class LibraryRow {
  const LibraryRow({
    required this.trackId,
    required this.title,
    required this.artists,
    required this.album,
    required this.durationMs,
    required this.isrc,
    required this.services,
    required this.addedAt,
    this.itemId,
  });

  final String trackId;
  final String title;
  final String artists;
  final String? album;
  final int? durationMs;
  final String? isrc;

  /// Dienste, in denen der Song bekannt ist (z. B. `{'spotify', 'tidal'}`).
  final Set<String> services;

  /// Frühestes „gespeichert am“ über alle Dienste.
  final DateTime? addedAt;

  /// Eintrags-ID, nur bei Abfragen einer Playlist (ein Song kann mehrfach
  /// vorkommen).
  final String? itemId;
}

class PlaylistRow {
  const PlaylistRow({
    required this.id,
    required this.name,
    required this.itemCount,
    required this.originService,
    required this.owner,
    required this.readable,
    this.folderId,
  });

  /// Ordner (`null` = oberste Ebene).
  final String? folderId;

  /// Eigene Playlist (nicht importiert) → bearbeitbar.
  bool get editable => originService == null;

  final String id;
  final String name;
  final int itemCount;
  final String? originService;
  final String? owner;
  final bool readable;
}

class FolderRow {
  const FolderRow(this.id, this.name);
  final String id;
  final String name;
}

/// Lesezugriffe für die Oberfläche.
class LibraryQuery {
  LibraryQuery(this.db);

  final AppDatabase db;

  int trackCount() =>
      db.raw.select('SELECT COUNT(*) AS n FROM track WHERE deleted_at IS NULL').first['n'] as int;

  int likedCount(String service) => db.raw.select(
        "SELECT COUNT(*) AS n FROM library_item WHERE service = ? AND entity_type = 'track' "
        'AND deleted_at IS NULL',
        [service],
      ).first['n'] as int;

  /// Songs der Bibliothek. Mit [playlistId] nur die Songs dieser Playlist,
  /// dann in Playlist-Reihenfolge ([sort] wird ignoriert).
  List<LibraryRow> tracks({
    String search = '',
    LibrarySort sort = LibrarySort.artist,
    bool ascending = true,
    int limit = 100000,
    String? playlistId,
    Set<String>? ids,
  }) {
    final args = <Object?>[];
    var join = '';
    if (playlistId != null) {
      join = 'JOIN playlist_item pi ON pi.track_id = t.id AND pi.playlist_id = ? AND pi.deleted_at IS NULL';
      args.add(playlistId);
    }
    var where = 't.deleted_at IS NULL';
    if (ids != null) {
      if (ids.isEmpty) return const [];
      where += ' AND t.id IN (${List.filled(ids.length, '?').join(', ')})';
      args.addAll(ids);
    }
    final match = ftsQuery(search);
    if (match != null) {
      where += ' AND t.id IN (SELECT track_id FROM track_fts WHERE track_fts MATCH ?)';
      args.add(match);
    }
    final dir = ascending ? 'ASC' : 'DESC';
    final order = playlistId != null ? 'pi.sort_key, pi.id' : switch (sort) {
      LibrarySort.title => 't.title COLLATE NOCASE $dir',
      LibrarySort.artist => 'artists COLLATE NOCASE $dir, album COLLATE NOCASE, t.title COLLATE NOCASE',
      LibrarySort.album => 'album COLLATE NOCASE $dir, t.title COLLATE NOCASE',
      LibrarySort.duration => 't.duration_ms $dir',
      LibrarySort.added => 'added_at $dir',
    };
    args.add(limit);

    final rows = db.raw.select('''
      SELECT t.id, t.duration_ms, t.isrc, ${playlistId != null ? 'pi.id' : 'NULL'} AS item_id,
        CASE WHEN t.version IS NULL THEN t.title ELSE t.title || ' (' || t.version || ')' END AS title,
        (SELECT group_concat(a.name, ', ' ORDER BY ta.position)
           FROM track_artist ta JOIN artist a ON a.id = ta.artist_id
          WHERE ta.track_id = t.id) AS artists,
        al.title AS album,
        (SELECT group_concat(DISTINCT st.service) FROM service_track st WHERE st.track_id = t.id) AS services,
        (SELECT MIN(li.saved_at) FROM library_item li
          WHERE li.entity_type = 'track' AND li.entity_id = t.id AND li.deleted_at IS NULL) AS added_at
      FROM track t
      $join
      LEFT JOIN album al ON al.id = t.album_id
      WHERE $where
      ORDER BY $order
      LIMIT ?
    ''', args);

    return [
      for (final r in rows)
        LibraryRow(
          trackId: r['id'] as String,
          title: r['title'] as String,
          artists: (r['artists'] as String?) ?? '',
          album: r['album'] as String?,
          durationMs: r['duration_ms'] as int?,
          isrc: r['isrc'] as String?,
          services: ((r['services'] as String?) ?? '').split(',').where((s) => s.isNotEmpty).toSet(),
          addedAt: r['added_at'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(r['added_at'] as int),
          itemId: r['item_id'] as String?,
        ),
    ];
  }

  List<PlaylistRow> playlists() {
    final rows = db.raw.select('''
      SELECT p.id, p.name, p.origin_service, p.origin_owner, p.origin_readable, p.folder_id,
        (SELECT COUNT(*) FROM playlist_item pi WHERE pi.playlist_id = p.id AND pi.deleted_at IS NULL) AS n
      FROM playlist p
      WHERE p.deleted_at IS NULL
      ORDER BY p.origin_service IS NOT NULL, p.name COLLATE NOCASE
    ''');
    return [
      for (final r in rows)
        PlaylistRow(
          id: r['id'] as String,
          name: r['name'] as String,
          itemCount: r['n'] as int,
          originService: r['origin_service'] as String?,
          owner: r['origin_owner'] as String?,
          readable: r['origin_readable'] == 1,
          folderId: r['folder_id'] as String?,
        ),
    ];
  }

  List<FolderRow> folders() => [
        for (final r in db.raw.select(
          'SELECT id, name FROM folder WHERE deleted_at IS NULL ORDER BY name COLLATE NOCASE',
        ))
          FolderRow(r['id'] as String, r['name'] as String),
      ];

  /// Wandelt Suchtext in eine sichere FTS5-Abfrage um: jedes Wort als
  /// Präfix-Suche, alle Wörter müssen vorkommen. `null` = keine Suche.
  static String? ftsQuery(String input) {
    final words = input
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll('"', ''))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return null;
    return words.map((w) => '"$w"*').join(' ');
  }
}
