import 'dart:convert';

import '../db/app_database.dart';
import '../db/synced_writer.dart';
import 'sync_diff.dart';

/// Eine Hub-Playlist wird in einen Dienst übertragen (LH-30).
class SyncTarget {
  const SyncTarget({
    required this.id,
    required this.playlistId,
    required this.service,
    required this.remotePlaylistId,
    required this.mode,
    required this.snapshot,
    required this.lastSyncedAt,
  });

  final String id;
  final String playlistId;
  final String service;

  /// `null`, solange die Playlist im Dienst noch nicht angelegt ist.
  final String? remotePlaylistId;
  final SyncMode mode;

  /// Track-IDs im Dienst nach dem letzten Sync (Basis des Drei-Wege-Vergleichs).
  final List<String>? snapshot;
  final DateTime? lastSyncedAt;
}

/// Protokolleintrag eines Sync-Vorgangs (LH-38).
class SyncRun {
  const SyncRun({
    required this.id,
    required this.targetId,
    required this.startedAt,
    required this.finishedAt,
    required this.status,
    required this.added,
    required this.removed,
    required this.unavailable,
    required this.log,
  });

  final String id;
  final String targetId;
  final DateTime startedAt;
  final DateTime? finishedAt;

  /// `running`, `ok`, `failed`.
  final String status;
  final int added;
  final int removed;

  /// Songs, die nicht übertragen werden konnten (Anzeige-Texte).
  final List<String> unavailable;
  final String? log;
}

/// Sync-Ziele und Protokoll in der Datenbank.
class SyncStore {
  SyncStore(this.db, {DateTime Function()? now})
      : _synced = SyncedWriter(db, now: now),
        _now = now ?? DateTime.now;

  final AppDatabase db;
  final SyncedWriter _synced;
  final DateTime Function() _now;

  List<SyncTarget> targets({String? playlistId}) => db.raw
      .select(
        'SELECT * FROM sync_target WHERE deleted_at IS NULL ${playlistId == null ? '' : 'AND playlist_id = ?'} '
        'ORDER BY service',
        [?playlistId],
      )
      .map(_target)
      .toList();

  SyncTarget? target(String id) =>
      db.raw.select('SELECT * FROM sync_target WHERE id = ? AND deleted_at IS NULL', [id]).map(_target).firstOrNull;

  /// Legt ein Sync-Ziel an. Je Playlist und Dienst gibt es höchstens eins.
  String addTarget(String playlistId, String service, {SyncMode mode = SyncMode.mirror, String? remotePlaylistId}) {
    if (targets(playlistId: playlistId).any((t) => t.service == service)) {
      throw StateError('Für diese Playlist gibt es schon ein Ziel in $service');
    }
    if (remotePlaylistId != null && targetForRemote(service, remotePlaylistId) != null) {
      throw StateError('Diese Playlist in $service ist schon mit einer anderen verknüpft');
    }
    return _synced.insert('sync_target', {
      'playlist_id': playlistId,
      'service': service,
      'remote_playlist_id': remotePlaylistId,
      'mode': mode.name,
    });
  }

  SyncTarget? targetForRemote(String service, String remotePlaylistId) => db.raw
      .select(
        'SELECT * FROM sync_target WHERE service = ? AND remote_playlist_id = ? AND deleted_at IS NULL',
        [service, remotePlaylistId],
      )
      .map(_target)
      .firstOrNull;

  void removeTarget(String id) => _synced.update('sync_target', id, {'deleted_at': _synced.nowMs});

  void setMode(String id, SyncMode mode) => _synced.update('sync_target', id, {'mode': mode.name});

  /// Sofort nach dem Anlegen im Dienst speichern, damit ein Abbruch keine
  /// zweite Playlist erzeugt.
  void setRemote(String id, String remotePlaylistId) =>
      _synced.update('sync_target', id, {'remote_playlist_id': remotePlaylistId});

  void saveSnapshot(String id, List<String> trackIds) => _synced.update('sync_target', id, {
        'last_synced_snapshot_json': jsonEncode(trackIds),
        'last_synced_at': _synced.nowMs,
      });

  /// Von der App angelegte Playlists im Dienst (ohne importierten Spiegel).
  /// Der Import überspringt sie, sonst stünden sie doppelt in der Bibliothek.
  Set<String> createdRemoteIds(String service) => {
        for (final r in db.raw.select(
          'SELECT remote_playlist_id AS id FROM sync_target WHERE service = ? AND deleted_at IS NULL '
          'AND remote_playlist_id IS NOT NULL AND remote_playlist_id NOT IN '
          '(SELECT origin_id FROM playlist WHERE origin_service = ? AND origin_id IS NOT NULL AND deleted_at IS NULL)',
          [service, service],
        ))
          r['id'] as String,
      };

  // ── Protokoll ────────────────────────────────────────────────────────────

  String startRun(String targetId) {
    final id = db.ids.generate();
    db.raw.execute(
      "INSERT INTO sync_run (id, sync_target_id, started_at, status) VALUES (?, ?, ?, 'running')",
      [id, targetId, _now().millisecondsSinceEpoch],
    );
    return id;
  }

  void finishRun(
    String runId, {
    required String status,
    int added = 0,
    int removed = 0,
    List<String> unavailable = const [],
    String? log,
  }) =>
      db.raw.execute(
        'UPDATE sync_run SET finished_at = ?, status = ?, added = ?, removed = ?, unavailable_json = ?, log = ? '
        'WHERE id = ?',
        [
          _now().millisecondsSinceEpoch,
          status,
          added,
          removed,
          unavailable.isEmpty ? null : jsonEncode(unavailable),
          log,
          runId,
        ],
      );

  /// Letzte Vorgänge, neueste zuerst.
  List<SyncRun> runs({String? targetId, int limit = 50}) => db.raw
      .select(
        'SELECT * FROM sync_run ${targetId == null ? '' : 'WHERE sync_target_id = ?'} '
        'ORDER BY started_at DESC, rowid DESC LIMIT ?',
        [?targetId, limit],
      )
      .map((r) => SyncRun(
            id: r['id'] as String,
            targetId: r['sync_target_id'] as String,
            startedAt: DateTime.fromMillisecondsSinceEpoch(r['started_at'] as int),
            finishedAt: r['finished_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['finished_at'] as int),
            status: r['status'] as String,
            added: r['added'] as int,
            removed: r['removed'] as int,
            unavailable: r['unavailable_json'] == null
                ? const []
                : (jsonDecode(r['unavailable_json'] as String) as List).cast<String>(),
            log: r['log'] as String?,
          ))
      .toList();

  static SyncTarget _target(Map<String, Object?> r) => SyncTarget(
        id: r['id']! as String,
        playlistId: r['playlist_id']! as String,
        service: r['service']! as String,
        remotePlaylistId: r['remote_playlist_id'] as String?,
        mode: SyncMode.values.byName(r['mode']! as String),
        snapshot: r['last_synced_snapshot_json'] == null
            ? null
            : (jsonDecode(r['last_synced_snapshot_json']! as String) as List).cast<String>(),
        lastSyncedAt:
            r['last_synced_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['last_synced_at']! as int),
      );
}
