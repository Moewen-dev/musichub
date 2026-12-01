import 'dart:async';

import '../../core/db/app_database.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_writer.dart';
import '../../core/log/app_logger.dart';
import '../../core/model/remote.dart';
import '../../core/sync/sync_store.dart';
import '../../core/net/api_client.dart';
import 'tidal_api.dart';
import '../../l10n/l10n.dart';

/// Importiert die Tidal-Sammlung: Favoriten (Tracks, Alben, Künstler) und
/// Playlists (eigene + in der Sammlung gespeicherte).
///
/// Tidal liefert Listen nur als IDs. Details (Titel, Künstler, ISRC …) werden
/// in Paketen à 20 nachgeladen – aber nur für Tracks, die noch nicht in der
/// Bibliothek bekannt sind. Wiederholte Importe sind dadurch schnell.
class TidalImporter {
  TidalImporter({required this.db, required this.api, this.beforeRemoval, AppLogger? logger})
      : _logger = logger ?? AppLogger.silent,
        _writer = LibraryWriter(db);

  static const jobType = 'tidal.import';
  static const _service = TidalConfig.service;

  final AppDatabase db;
  final TidalApi api;

  /// Wird einmal aufgerufen, bevor Playlists/Songs entfernt werden (Backup).
  final void Function()? beforeRemoval;
  final AppLogger _logger;
  final LibraryWriter _writer;

  static const _weights = {'tracks': 0.4, 'albums': 0.05, 'artists': 0.05, 'playlists': 0.5};

  Future<void> run(JobContext ctx) async {
    final state = ctx.resumeState ?? {};
    final done = {...(state['done'] as List? ?? const []).cast<String>()};
    final playlistsDone = {...(state['playlistsDone'] as List? ?? const []).cast<String>()};
    void save() => ctx.checkpoint({'done': done.toList(), 'playlistsDone': playlistsDone.toList()});
    double base() => _weights.entries.where((e) => done.contains(e.key)).fold(0.0, (s, e) => s + e.value);

    final me = await api.me();
    _logger.info('tidal', 'Import gestartet für Konto ${me.id} (${me.country})');

    if (!done.contains('tracks')) {
      ctx.progress(base(), L10n.current.progressTidalFavorites);
      final refs = await _collect(ctx, api.favoriteTracks(), type: 'tracks');
      final ids = await _resolveTracks(ctx, refs, me, base(), _weights['tracks']!, L10n.current.progressFavoriteSongs);
      db.transaction(() {
        final seen = <String>{};
        for (final (ref, trackId) in ids) {
          _writer.markSaved(_service, 'track', trackId, ref.addedAt);
          seen.add(trackId);
        }
        _writer.unmarkSavedExcept(_service, 'track', seen);
      });
      _logger.info('tidal', 'Favoriten-Songs: ${ids.length}');
      done.add('tracks');
      save();
    }

    if (!done.contains('albums')) {
      ctx.progress(base(), L10n.current.progressFavoriteAlbums);
      final refs = await _collect(ctx, api.favoriteAlbums(), type: 'albums');
      final added = {for (final r in refs) r.id: r.addedAt};
      final albums = await api.albums(refs.map((r) => r.id).toList(), me);
      db.transaction(() {
        final seen = <String>{};
        for (final a in albums) {
          final id = _writer.upsertAlbum(_service, a);
          _writer.markSaved(_service, 'album', id, added[a.id]);
          seen.add(id);
        }
        _writer.unmarkSavedExcept(_service, 'album', seen);
      });
      done.add('albums');
      save();
    }

    if (!done.contains('artists')) {
      ctx.progress(base(), L10n.current.progressFavoriteArtists);
      final refs = await _collect(ctx, api.favoriteArtists(), type: 'artists');
      final added = {for (final r in refs) r.id: r.addedAt};
      final artists = await api.artists(refs.map((r) => r.id).toList(), me);
      db.transaction(() {
        final seen = <String>{};
        for (final a in artists) {
          final id = _writer.upsertArtist(_service, a);
          _writer.markSaved(_service, 'artist', id, added[a.id]);
          seen.add(id);
        }
        _writer.unmarkSavedExcept(_service, 'artist', seen);
      });
      done.add('artists');
      save();
    }

    if (!done.contains('playlists')) {
      await _importPlaylists(ctx, me, base(), _weights['playlists']!, playlistsDone, save);
      done.add('playlists');
      save();
    }

    ctx.progress(1, L10n.current.jobDone(L10n.current.jobTidalImport));
    _logger.info('tidal', 'Import abgeschlossen');
  }

  Future<void> _importPlaylists(
    JobContext ctx,
    TidalUser me,
    double base,
    double weight,
    Set<String> playlistsDone,
    void Function() save,
  ) async {
    ctx.progress(base, L10n.current.progressListingPlaylists);
    final byId = <String, RemotePlaylist>{};
    await for (final p in api.ownPlaylists(me)) {
      byId[p.id] = p;
    }
    await for (final p in api.collectionPlaylists(me)) {
      byId.putIfAbsent(p.id, () => p); // eigene Playlists haben Vorrang
    }
    final generated = byId.values.where((p) => p.generated).toList();
    if (generated.isNotEmpty) {
      _logger.info('tidal', '${generated.length} Radio(s)/Mix(e) übersprungen: ${generated.map((p) => p.name).join(', ')}');
    }
    // Von der App für den Sync angelegte Playlists sind schon in der Bibliothek.
    final created = SyncStore(db).createdRemoteIds(_service);
    final playlists = byId.values.where((p) => !p.generated && !created.contains(p.id)).toList();

    // Nicht mehr in der Sammlung (oder Radio) → aus der Bibliothek nehmen.
    final stale = _writer.stalePlaylists(_service, {for (final p in playlists) p.id});
    if (stale.isNotEmpty) {
      beforeRemoval?.call();
      final removedTracks = db.transaction(() => _writer.removePlaylists(stale));
      _logger.info('tidal', '${stale.length} Playlist(s) entfernt, dadurch $removedTracks Song(s) ohne Verwendung');
    }

    for (var i = 0; i < playlists.length; i++) {
      ctx.throwIfCancelled();
      final p = playlists[i];
      if (playlistsDone.contains(p.id)) continue;
      final from = base + weight * i / playlists.length;
      final to = base + weight * (i + 1) / playlists.length;

      final upsert = db.transaction(() => _writer.upsertPlaylist(p));
      if (upsert.contentChanged || _writer.playlistNeedsRepair(upsert.id)) {
        try {
          final refs = await _collect(ctx, api.playlistItems(p.id, me), type: 'tracks');
          final ids = await _resolveTracks(ctx, refs, me, from, to - from, L10n.current.progressPlaylistOf(i + 1, playlists.length, p.name));
          db.transaction(() {
            _writer.replacePlaylistItems(upsert.id, [for (final (ref, id) in ids) RemoteEntry(id, ref.addedAt)]);
          });
          if (p.trackCount != null && ids.length != p.trackCount) {
            _logger.info('tidal', 'Playlist "${p.name}": ${ids.length} von ${p.trackCount} Einträgen übernommen '
                '(Videos und nicht mehr verfügbare Songs fallen weg)');
          }
        } on ApiException catch (e) {
          if (e.statusCode != 403 && e.statusCode != 404) rethrow;
          _logger.warning('tidal', 'Playlist "${p.name}" nicht lesbar (HTTP ${e.statusCode})');
          db.raw.execute('UPDATE playlist SET origin_readable = 0 WHERE id = ?', [upsert.id]);
        }
      }
      playlistsDone.add(p.id);
      save();
    }
    _logger.info('tidal', 'Playlists: ${playlists.length}');
  }

  /// Sammelt alle Referenzen eines Typs (z. B. nur Tracks, keine Videos).
  Future<List<TidalRef>> _collect(JobContext ctx, Stream<TidalRef> refs, {required String type}) async {
    final result = <TidalRef>[];
    await for (final r in refs) {
      ctx.throwIfCancelled();
      if (r.type == type) result.add(r);
    }
    return result;
  }

  /// Ordnet jeder Referenz die eigene Track-ID zu. Unbekannte Tracks werden
  /// in Paketen geladen und angelegt. Reihenfolge bleibt erhalten; Tracks,
  /// die Tidal nicht (mehr) liefert, fallen heraus.
  Future<List<(TidalRef, String)>> _resolveTracks(
    JobContext ctx,
    List<TidalRef> refs,
    TidalUser me,
    double base,
    double weight,
    String label,
  ) async {
    final known = <String, String>{};
    final unknownSet = <String>{}; // LinkedHashSet: Reihenfolge bleibt erhalten
    for (final r in refs) {
      final id = _writer.knownTrackId(_service, r.id);
      if (id != null) {
        known[r.id] = id;
      } else {
        unknownSet.add(r.id);
      }
    }
    final unknown = unknownSet.toList();

    const chunk = 100;
    for (var i = 0; i < unknown.length; i += chunk) {
      ctx.throwIfCancelled();
      final part = unknown.sublist(i, (i + chunk).clamp(0, unknown.length));
      final tracks = await api.tracks(part, me);
      db.transaction(() {
        for (final t in tracks) {
          known[t.id] = _writer.upsertTrack(t);
        }
      });
      final progress = unknown.isEmpty ? 1.0 : (i + part.length) / unknown.length;
      ctx.progress(base + weight * progress, L10n.current.progressNewSongs(label, i + part.length, unknown.length));
      await Future<void>.delayed(Duration.zero);
    }
    if (unknown.isEmpty) ctx.progress(base + weight, label);

    return [
      for (final r in refs)
        if (known[r.id] != null) (r, known[r.id]!),
    ];
  }
}
