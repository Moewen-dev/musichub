import '../db/app_database.dart';
import '../library/library_writer.dart';
import '../library/playlist_editor.dart';
import '../log/app_logger.dart';
import '../matching/match_store.dart';
import '../model/remote.dart';
import 'sync_diff.dart';
import 'sync_remote.dart';
import 'sync_store.dart';
import '../../l10n/l10n.dart';

/// Vorschau eines Sync-Vorgangs (LH-32), Grundlage der Bestätigung.
class SyncPreview {
  const SyncPreview({
    required this.target,
    required this.playlistName,
    required this.hubEditable,
    required this.createRemote,
    required this.firstLink,
    required this.diff,
    required this.unresolved,
    required this.unavailable,
    required this.labels,
  });

  final SyncTarget target;
  final String playlistName;

  /// Eigene Playlist: externe Änderungen lassen sich übernehmen.
  final bool hubEditable;

  /// Die Playlist wird im Dienst neu angelegt.
  final bool createRemote;

  /// Erster Sync gegen eine vorhandene, nicht leere Playlist im Dienst:
  /// braucht eine ausdrückliche Bestätigung (Pflichtenheft Kap. 6).
  final bool firstLink;

  final SyncDiff diff;

  /// Hub-Songs ohne Zuordnung zum Dienst (eigene Track-IDs).
  final List<String> unresolved;

  /// Zugeordnet, im Dienst aber nicht abspielbar (eigene Track-IDs).
  final List<String> unavailable;

  /// Anzeige-Text „Titel – Künstler“ je Track-ID im Dienst.
  final Map<String, String> labels;

  String label(String remoteTrackId) => labels[remoteTrackId] ?? remoteTrackId;

  bool get hasChanges => createRemote || !diff.isEmpty;
}

class SyncResult {
  const SyncResult({required this.added, required this.removed, required this.moved, required this.adopted, required this.verified});
  final int added;
  final int removed;
  final int moved;

  /// Externe Änderungen, die in den Hub übernommen wurden.
  final int adopted;

  /// Zustand im Dienst entspricht danach genau dem Soll.
  final bool verified;
}

/// Überträgt eine Hub-Playlist in einen Dienst (Pflichtenheft Kap. 6).
///
/// Wiederaufnahme: Der Snapshot wird erst am Ende gespeichert. Bricht ein
/// Lauf ab, vergleicht der nächste neu mit dem tatsächlichen Stand im Dienst;
/// schon Erledigtes gilt dort als `h == r` und wird nicht wiederholt.
class PlaylistSync {
  PlaylistSync({required this.db, required this.remote, this.beforeSync, AppLogger? logger, DateTime Function()? now})
      : store = SyncStore(db, now: now),
        _matches = MatchStore(db, now: now),
        _writer = LibraryWriter(db, now: now),
        _editor = PlaylistEditor(db, now: now),
        _logger = logger ?? AppLogger.silent;

  final AppDatabase db;
  final SyncRemote remote;

  /// Wird vor jedem schreibenden Lauf aufgerufen (Auto-Backup).
  final void Function()? beforeSync;
  final SyncStore store;
  final MatchStore _matches;
  final LibraryWriter _writer;
  final PlaylistEditor _editor;
  final AppLogger _logger;

  String get _service => remote.service;

  /// [adopt]: Entscheidung je externer Änderung (Track-ID im Dienst →
  /// übernehmen). Ohne Eintrag wird bei eigenen Playlists übernommen, bei
  /// importierten überschrieben.
  Future<SyncPreview> preview(SyncTarget target, {Map<String, bool> adopt = const {}}) async {
    _checkService(target);
    final playlist = db.raw.select(
      'SELECT name, origin_service FROM playlist WHERE id = ? AND deleted_at IS NULL',
      [target.playlistId],
    ).firstOrNull;
    if (playlist == null) throw StateError('Playlist gibt es nicht mehr');
    final editable = playlist['origin_service'] == null;

    final remoteItems =
        target.remotePlaylistId == null ? const <RemoteItem>[] : await remote.playlistItems(target.remotePlaylistId!);
    final hub = _resolveHub(target.playlistId, remoteItems);

    final diff = diffPlaylist(
      hub: hub.ids,
      remote: remoteItems,
      snapshot: target.snapshot,
      mode: target.mode,
      adoptExternal: (id) => editable && (adopt[id] ?? true),
    );

    final shown = {...diff.added, ...diff.removed, for (final e in diff.external) e.trackId};
    return SyncPreview(
      target: target,
      playlistName: playlist['name'] as String,
      hubEditable: editable,
      createRemote: target.remotePlaylistId == null,
      firstLink: target.remotePlaylistId != null && target.snapshot == null && remoteItems.isNotEmpty,
      diff: diff,
      unresolved: hub.unresolved,
      unavailable: hub.unavailable,
      labels: await _labels(shown),
    );
  }

  /// Führt den Sync aus. Vergleicht dafür neu (der Stand im Dienst kann sich
  /// seit der Vorschau geändert haben).
  Future<SyncResult> run(
    SyncTarget target, {
    Map<String, bool> adopt = const {},
    void Function(String message)? progress,
  }) async {
    beforeSync?.call();
    final runId = store.startRun(target.id);
    var current = target;
    try {
      progress?.call(L10n.current.progressComparing);
      var plan = await preview(current, adopt: adopt);

      if (current.remotePlaylistId == null) {
        progress?.call(L10n.current.progressCreatingPlaylist(_serviceName()));
        final remoteId = await remote.createPlaylist(plan.playlistName);
        store.setRemote(current.id, remoteId);
        current = store.target(current.id)!;
        _logger.info('sync', 'Playlist in $_service angelegt');
      }
      final remoteId = current.remotePlaylistId!;

      var step = 0;
      for (final op in plan.diff.ops) {
        step++;
        progress?.call(L10n.current.progressTransferring(step, plan.diff.ops.length));
        switch (op) {
          case RemoveOp(:final items):
            await remote.removeItems(remoteId, items);
          case MoveOp(:final items, :final beforeItemId):
            await remote.moveItems(remoteId, items, beforeItemId: beforeItemId);
          case AddOp(:final trackIds, :final beforeItemId):
            await remote.addItems(remoteId, trackIds, beforeItemId: beforeItemId);
        }
      }

      final adopted = plan.hubEditable ? await _adoptIntoHub(current.playlistId, plan) : 0;

      progress?.call(L10n.current.progressVerifying);
      final after = [for (final i in await remote.playlistItems(remoteId)) i.trackId];
      store.saveSnapshot(current.id, after);
      final verified = _sameList(after, plan.diff.desired);
      if (!verified) _logger.warning('sync', 'Stand im Dienst weicht nach dem Sync vom Soll ab');

      final skipped = [...plan.unresolved, ...plan.unavailable];
      store.finishRun(
        runId,
        status: 'ok',
        added: plan.diff.added.length,
        removed: plan.diff.removed.length,
        unavailable: _trackLabels(skipped),
        log: [
          if (plan.createRemote) L10n.current.syncLogCreated,
          if (plan.diff.moved > 0) L10n.current.syncLogMoved(plan.diff.moved),
          if (adopted > 0) L10n.current.syncLogAdopted(adopted),
          if (!verified) L10n.current.syncLogNotVerified,
        ].join(' · '),
      );
      return SyncResult(
        added: plan.diff.added.length,
        removed: plan.diff.removed.length,
        moved: plan.diff.moved,
        adopted: adopted,
        verified: verified,
      );
    } on Object catch (e, st) {
      _logger.error('sync', 'Sync fehlgeschlagen', e, st);
      store.finishRun(runId, status: 'failed', log: e.toString());
      rethrow;
    }
  }

  // ── Hub-Seite ────────────────────────────────────────────────────────────

  /// Hub-Playlist als Track-IDs des Dienstes. Hat ein Song im Dienst schon
  /// eine andere (gleichwertige) ID, wird diese genommen statt ausgetauscht.
  _Hub _resolveHub(String playlistId, List<RemoteItem> remoteItems) {
    final trackIds = [
      for (final r in db.raw.select(
        'SELECT track_id FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL ORDER BY sort_key',
        [playlistId],
      ))
        r['track_id'] as String,
    ];
    final inHub = trackIds.toSet();
    final alias = <String, String>{};
    for (final item in remoteItems) {
      final own = _hubTrackFor(item.trackId);
      if (own != null && inHub.contains(own)) alias.putIfAbsent(own, () => item.trackId);
    }

    final ids = <String>[], unresolved = <String>[], unavailable = <String>[];
    final cache = <String, String?>{};
    for (final t in trackIds) {
      final id = alias[t] ?? cache.putIfAbsent(t, () => _matches.resolve(t, _service));
      if (id == null) {
        unresolved.add(t);
      } else if (!alias.containsKey(t) && !_available(id)) {
        unavailable.add(t);
      } else {
        ids.add(id);
      }
    }
    return _Hub(ids, unresolved, unavailable);
  }

  String? _hubTrackFor(String serviceTrackId) =>
      db.raw.select(
        'SELECT track_id FROM service_track WHERE service = ? AND service_track_id = ? AND track_id IS NOT NULL',
        [_service, serviceTrackId],
      ).firstOrNull?['track_id'] as String? ??
      db.raw.select(
        "SELECT track_id FROM match WHERE service = ? AND service_track_id = ? AND deleted_at IS NULL "
        "AND status IN ('confirmed', 'auto') ORDER BY status = 'confirmed' DESC LIMIT 1",
        [_service, serviceTrackId],
      ).firstOrNull?['track_id'] as String?;

  bool _available(String serviceTrackId) =>
      db.raw.select(
        'SELECT available FROM service_track WHERE service = ? AND service_track_id = ?',
        [_service, serviceTrackId],
      ).firstOrNull?['available'] !=
      0;

  /// Übernimmt externe Änderungen in die eigene Playlist (mit Rückgängig).
  Future<int> _adoptIntoHub(String playlistId, SyncPreview plan) async {
    final changes = [for (final e in plan.diff.external) if (_isAdopted(e, plan)) e];
    if (changes.isEmpty) return 0;

    final unknown = [for (final e in changes) if (e.added && _hubTrackFor(e.trackId) == null) e.trackId];
    final fetched = {for (final t in unknown.isEmpty ? const <RemoteTrack>[] : await remote.tracks(unknown)) t.id: t};

    return _editor.undo.record(L10n.current.undoAdoptedFrom(_serviceName()), () {
      var count = 0;
      for (final e in changes) {
        final hubTrack = _hubTrackFor(e.trackId) ?? (fetched[e.trackId] == null ? null : _writer.upsertTrack(fetched[e.trackId]!));
        if (hubTrack == null) continue;
        if (e.added) {
          for (var i = 0; i < e.delta; i++) {
            final itemId = _editor.addTracks(playlistId, [hubTrack]).single;
            _placeLikeRemote(playlistId, itemId, e.trackId, plan.diff.desired);
          }
        } else {
          final items = _hubItems(playlistId).where((r) => r.$2 == hubTrack).map((r) => r.$1).toList();
          _editor.removeItems(playlistId, items.reversed.take(-e.delta));
        }
        count++;
      }
      return count;
    });
  }

  /// Externe Änderung, die laut Soll übernommen wird (Soll = Stand im Dienst).
  bool _isAdopted(ExternalChange e, SyncPreview plan) {
    final inDesired = plan.diff.desired.where((id) => id == e.trackId).length;
    return inDesired != _hubCount(plan, e.trackId);
  }

  int _hubCount(SyncPreview plan, String remoteTrackId) {
    final own = _hubTrackFor(remoteTrackId);
    if (own == null) return 0;
    return db.raw.select(
      'SELECT count(*) AS n FROM playlist_item WHERE playlist_id = ? AND track_id = ? AND deleted_at IS NULL',
      [plan.target.playlistId, own],
    ).first['n'] as int;
  }

  /// Setzt einen übernommenen Eintrag hinter seinen Vorgänger im Soll.
  void _placeLikeRemote(String playlistId, String itemId, String remoteTrackId, List<String> desired) {
    final at = desired.indexOf(remoteTrackId);
    final items = _hubItems(playlistId);
    var index = 0;
    if (at > 0) {
      final previous = _hubTrackFor(desired[at - 1]);
      final i = items.lastIndexWhere((r) => r.$2 == previous && r.$1 != itemId);
      if (i >= 0) index = i + 1;
    }
    final current = items.indexWhere((r) => r.$1 == itemId);
    if (current >= 0 && current != index) {
      _editor.move(playlistId, itemId, current < index ? index - 1 : index);
    }
  }

  List<(String, String)> _hubItems(String playlistId) => [
        for (final r in db.raw.select(
          'SELECT id, track_id FROM playlist_item WHERE playlist_id = ? AND deleted_at IS NULL ORDER BY sort_key',
          [playlistId],
        ))
          (r['id'] as String, r['track_id'] as String),
      ];

  // ── Anzeige ──────────────────────────────────────────────────────────────

  Future<Map<String, String>> _labels(Set<String> remoteIds) async {
    final labels = <String, String>{};
    for (final id in remoteIds) {
      final row = db.raw.select(
        'SELECT title, artists FROM service_track WHERE service = ? AND service_track_id = ?',
        [_service, id],
      ).firstOrNull;
      if (row != null) labels[id] = '${row['title']} – ${row['artists']}';
    }
    final missing = remoteIds.where((id) => !labels.containsKey(id)).toList();
    if (missing.isNotEmpty) {
      try {
        for (final t in await remote.tracks(missing)) {
          _writer.rememberServiceTrack(t);
          labels[t.id] = '${t.title} – ${t.artistNames}';
        }
      } on Object catch (e) {
        _logger.warning('sync', 'Details für ${missing.length} Song(s) nicht geladen', e);
      }
    }
    return labels;
  }

  List<String> _trackLabels(List<String> trackIds) => [
        for (final id in trackIds)
          db.raw.select(
                "SELECT t.title || ' – ' || coalesce((SELECT group_concat(a.name, ', ') FROM track_artist ta "
                'JOIN artist a ON a.id = ta.artist_id WHERE ta.track_id = t.id), ?) AS label FROM track t WHERE t.id = ?',
                ['?', id],
              ).firstOrNull?['label'] as String? ??
              id,
      ];

  String _serviceName() => _service == 'tidal' ? 'Tidal' : (_service == 'spotify' ? 'Spotify' : _service);

  void _checkService(SyncTarget target) {
    if (target.service != _service) throw ArgumentError('Ziel ${target.service} passt nicht zu $_service');
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _Hub {
  const _Hub(this.ids, this.unresolved, this.unavailable);
  final List<String> ids;
  final List<String> unresolved;
  final List<String> unavailable;
}
