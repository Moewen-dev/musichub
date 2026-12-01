import 'dart:async';

import '../../core/db/app_database.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_writer.dart';
import '../../core/log/app_logger.dart';
import '../../core/model/remote.dart';
import '../../core/net/api_client.dart';
import 'spotify_api.dart';
import '../../l10n/l10n.dart';

/// Importiert die Spotify-Bibliothek über die Web API.
///
/// Phasen: Likes → Alben → Künstler → Playlists. Abgeschlossene Phasen und
/// bereits importierte Playlists werden als Checkpoint gespeichert; nach
/// einem Abbruch geht es dort weiter.
class SpotifyImporter {
  SpotifyImporter({required this.db, required this.api, AppLogger? logger})
      : _logger = logger ?? AppLogger.silent,
        _writer = LibraryWriter(db);

  static const jobType = 'spotify.import';
  static const _service = SpotifyConfig.service;

  final AppDatabase db;
  final SpotifyApi api;
  final AppLogger _logger;
  final LibraryWriter _writer;

  // Anteil der Phasen am Gesamtfortschritt.
  static const _weights = {'liked': 0.35, 'albums': 0.05, 'artists': 0.05, 'playlists': 0.55};

  Future<void> run(JobContext ctx) async {
    final state = ctx.resumeState ?? {};
    final done = {...(state['done'] as List? ?? const []).cast<String>()};
    final playlistsDone = {...(state['playlistsDone'] as List? ?? const []).cast<String>()};

    void save() => ctx.checkpoint({'done': done.toList(), 'playlistsDone': playlistsDone.toList()});

    double base() => _weights.entries.where((e) => done.contains(e.key)).fold(0.0, (s, e) => s + e.value);

    final me = await api.me();
    _logger.info('spotify', 'Import gestartet für Konto ${me.id}');

    if (!done.contains('liked')) {
      await _importLiked(ctx, base(), _weights['liked']!);
      done.add('liked');
      save();
    }
    if (!done.contains('albums')) {
      await _importAlbums(ctx, base());
      done.add('albums');
      save();
    }
    if (!done.contains('artists')) {
      await _importArtists(ctx, base());
      done.add('artists');
      save();
    }
    if (!done.contains('playlists')) {
      await _importPlaylists(ctx, me, base(), _weights['playlists']!, playlistsDone, save);
      done.add('playlists');
      save();
    }
    ctx.progress(1, L10n.current.jobDone(L10n.current.jobSpotifyImport));
    _logger.info('spotify', 'Import abgeschlossen');
  }

  Future<void> _importLiked(JobContext ctx, double base, double weight) async {
    var total = 0;
    var count = 0;
    final seen = <String>{};
    final buffer = <RemoteEntry<RemoteTrack>>[];

    Future<void> flush() async {
      db.transaction(() {
        for (final e in buffer) {
          final id = _writer.upsertTrack(e.item);
          _writer.markSaved(_service, 'track', id, e.addedAt);
          seen.add(id);
        }
      });
      count += buffer.length;
      buffer.clear();
      ctx.progress(base + weight * (total == 0 ? 1 : count / total), L10n.current.progressFavorites(count, total));
      await Future<void>.delayed(Duration.zero); // UI atmen lassen
    }

    await for (final entry in api.savedTracks(onTotal: (t) => total = t)) {
      ctx.throwIfCancelled();
      buffer.add(entry);
      if (buffer.length >= 50) await flush();
    }
    if (buffer.isNotEmpty) await flush();

    final removed = db.transaction(() => _writer.unmarkSavedExcept(_service, 'track', seen));
    _logger.info('spotify', 'Lieblingssongs: $count importiert, $removed entfernt');
  }

  Future<void> _importAlbums(JobContext ctx, double base) async {
    ctx.progress(base, L10n.current.progressSavedAlbums);
    final seen = <String>{};
    final entries = <RemoteEntry<RemoteAlbum>>[];
    await for (final e in api.savedAlbums()) {
      ctx.throwIfCancelled();
      entries.add(e);
    }
    db.transaction(() {
      for (final e in entries) {
        final id = _writer.upsertAlbum(_service, e.item);
        _writer.markSaved(_service, 'album', id, e.addedAt);
        seen.add(id);
      }
      _writer.unmarkSavedExcept(_service, 'album', seen);
    });
    _logger.info('spotify', 'Alben: ${entries.length}');
  }

  Future<void> _importArtists(JobContext ctx, double base) async {
    ctx.progress(base, L10n.current.progressFollowedArtists);
    final artists = <RemoteArtist>[];
    await for (final a in api.followedArtists()) {
      ctx.throwIfCancelled();
      artists.add(a);
    }
    final seen = <String>{};
    db.transaction(() {
      for (final a in artists) {
        final id = _writer.upsertArtist(_service, a);
        _writer.markSaved(_service, 'artist', id, null);
        seen.add(id);
      }
      _writer.unmarkSavedExcept(_service, 'artist', seen);
    });
    _logger.info('spotify', 'Künstler: ${artists.length}');
  }

  Future<void> _importPlaylists(
    JobContext ctx,
    SpotifyUser me,
    double base,
    double weight,
    Set<String> playlistsDone,
    void Function() save,
  ) async {
    ctx.progress(base, L10n.current.progressListingPlaylists);
    final playlists = <RemotePlaylist>[];
    await for (final p in api.playlists(me)) {
      playlists.add(p);
    }

    var skippedForeign = 0;
    for (var i = 0; i < playlists.length; i++) {
      ctx.throwIfCancelled();
      final p = playlists[i];
      final progress = base + weight * (i / playlists.length);
      if (playlistsDone.contains(p.id)) continue;

      final upsert = db.transaction(() => _writer.upsertPlaylist(p));
      if (!p.readable) {
        skippedForeign++;
      } else if (upsert.contentChanged) {
        ctx.progress(progress, L10n.current.progressPlaylistOf(i + 1, playlists.length, p.name));
        await _importPlaylistItems(ctx, p, upsert.id);
      }
      playlistsDone.add(p.id);
      save();
    }
    _logger.info(
      'spotify',
      'Playlists: ${playlists.length}, davon $skippedForeign fremde (Inhalte per API nicht lesbar)',
    );
  }

  Future<void> _importPlaylistItems(JobContext ctx, RemotePlaylist p, String playlistId) async {
    final entries = <RemoteEntry<RemoteTrack>>[];
    try {
      await for (final e in api.playlistItems(p.id)) {
        ctx.throwIfCancelled();
        entries.add(e);
      }
    } on ApiException catch (e) {
      if (e.statusCode == 403 || e.statusCode == 404) {
        // Spotify gibt die Inhalte nicht heraus → als nicht lesbar markieren.
        _logger.warning('spotify', 'Playlist "${p.name}" nicht lesbar (HTTP ${e.statusCode})');
        db.raw.execute('UPDATE playlist SET origin_readable = 0 WHERE id = ?', [playlistId]);
        return;
      }
      rethrow;
    }
    db.transaction(() {
      final ids = [for (final e in entries) RemoteEntry(_writer.upsertTrack(e.item), e.addedAt)];
      _writer.replacePlaylistItems(playlistId, ids);
    });
    await Future<void>.delayed(Duration.zero);
  }
}
