import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../core/db/app_database.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_writer.dart';
import '../../core/log/app_logger.dart';
import '../../core/model/remote.dart';
import 'spotify_api.dart';
import '../../l10n/l10n.dart';

/// Inhalt des Spotify-Datenexports „Kontodaten“ (my_spotify_data.zip).
class SpotifyExportData {
  SpotifyExportData({
    required this.likedTracks,
    required this.albums,
    required this.artists,
    required this.playlists,
  });

  final List<RemoteTrack> likedTracks;
  final List<RemoteAlbum> albums;
  final List<RemoteArtist> artists;
  final List<(RemotePlaylist, List<RemoteEntry<RemoteTrack>>)> playlists;

  bool get isEmpty => likedTracks.isEmpty && albums.isEmpty && artists.isEmpty && playlists.isEmpty;
}

/// Fehler beim Einlesen eines Spotify-Exports. Der Text entsteht erst beim
/// Anzeigen ([message]); so passt er zur Oberflächensprache, auch wenn der
/// Fehler in einem Hintergrund-Isolate geworfen wurde.
class SpotifyExportException implements Exception {
  SpotifyExportException(this._text);
  final String Function(AppLocalizations) _text;
  String get message => _text(L10n.current);
  @override
  String toString() => message;
}

/// Liest den Datenexport und übernimmt ihn in die Bibliothek.
///
/// Der Export enthält Spotify-Track-IDs (aus den URIs), aber keine ISRC und
/// keine Dauer. Werden dieselben Songs später über die API importiert,
/// ergänzt der LibraryWriter die fehlenden Angaben.
class SpotifyExportImporter {
  SpotifyExportImporter({required this.db, AppLogger? logger})
      : _logger = logger ?? AppLogger.silent,
        _writer = LibraryWriter(db);

  static const jobType = 'spotify.export_import';

  /// Playlists aus dem Export haben keine Spotify-ID, daher eigener
  /// Herkunftsdienst (Schlüssel = Playlist-Name).
  static const exportPlaylistService = 'spotify-export';

  final AppDatabase db;
  final AppLogger _logger;
  final LibraryWriter _writer;

  Future<void> run(JobContext ctx) async {
    final path = ctx.payload['path'] as String?;
    if (path == null) throw SpotifyExportException((l) => l.exportNoPath);

    ctx.progress(0.02, L10n.current.exportReading);
    final data = await _parseInBackground(path);
    if (data.isEmpty) {
      throw SpotifyExportException((l) => l.exportNoLibrary);
    }
    ctx.throwIfCancelled();

    final total = data.likedTracks.length +
        data.playlists.fold<int>(0, (s, p) => s + p.$2.length) +
        data.albums.length +
        data.artists.length;
    var done = 0;
    void tick(String message) => ctx.progress(0.05 + 0.95 * done / (total == 0 ? 1 : total), message);

    const chunk = 200;
    for (var i = 0; i < data.likedTracks.length; i += chunk) {
      ctx.throwIfCancelled();
      final part = data.likedTracks.skip(i).take(chunk).toList();
      db.transaction(() {
        for (final t in part) {
          final id = _writer.upsertTrack(t);
          // Der Export kennt kein „hinzugefügt am“ für Likes.
          _writer.markSaved(SpotifyConfig.service, 'track', id, null);
        }
      });
      done += part.length;
      tick(L10n.current.progressFavorites(i + part.length, data.likedTracks.length));
      await Future<void>.delayed(Duration.zero);
    }

    db.transaction(() {
      for (final a in data.albums) {
        _writer.markSaved(SpotifyConfig.service, 'album', _writer.upsertAlbum(SpotifyConfig.service, a), null);
      }
      for (final a in data.artists) {
        _writer.markSaved(SpotifyConfig.service, 'artist', _writer.upsertArtist(SpotifyConfig.service, a), null);
      }
    });
    done += data.albums.length + data.artists.length;

    for (final (playlist, entries) in data.playlists) {
      ctx.throwIfCancelled();
      tick(L10n.current.progressPlaylist(playlist.name));
      db.transaction(() {
        final upsert = _writer.upsertPlaylist(playlist);
        if (upsert.contentChanged) {
          final ids = [for (final e in entries) RemoteEntry(_writer.upsertTrack(e.item), e.addedAt)];
          _writer.replacePlaylistItems(upsert.id, ids);
        }
      });
      done += entries.length;
      await Future<void>.delayed(Duration.zero);
    }

    ctx.progress(1, L10n.current.exportDone);
    _logger.info(
      'spotify',
      'Datenexport: ${data.likedTracks.length} Likes, ${data.playlists.length} Playlists, '
          '${data.albums.length} Alben, ${data.artists.length} Künstler',
    );
  }

  // ── Parser ───────────────────────────────────────────────────────────────

  /// Entpacken und JSON-Parsen im Hintergrund-Isolate, damit die UI flüssig
  /// bleibt. Statisch, damit die Closure nur den Pfad mitnimmt (keine
  /// Datenbankverbindung – die ließe sich nicht an ein Isolate senden).
  static Future<SpotifyExportData> _parseInBackground(String path) =>
      Isolate.run(() => parseZip(File(path).readAsBytesSync()));

  static SpotifyExportData parseZip(Uint8List bytes) {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      archive = Archive();
    }
    if (archive.isEmpty) {
      throw SpotifyExportException((l) => l.exportBadZip);
    }
    final files = <String, String>{};
    for (final f in archive.files) {
      if (!f.isFile) continue;
      final name = f.name.split('/').last;
      if (name == 'YourLibrary.json' || RegExp(r'^Playlist\d*\.json$').hasMatch(name)) {
        files[name] = utf8.decode(f.readBytes() ?? Uint8List(0), allowMalformed: true);
      }
    }
    return parseFiles(files);
  }

  /// [files]: Dateiname → JSON-Inhalt.
  static SpotifyExportData parseFiles(Map<String, String> files) {
    final liked = <RemoteTrack>[];
    final albums = <RemoteAlbum>[];
    final artists = <RemoteArtist>[];
    final playlists = <(RemotePlaylist, List<RemoteEntry<RemoteTrack>>)>[];

    final library = files['YourLibrary.json'];
    if (library != null) {
      final json = (jsonDecode(library) as Map).cast<String, Object?>();
      for (final t in (json['tracks'] as List? ?? const [])) {
        final m = (t as Map).cast<String, Object?>();
        final track = _track(m['uri'], m['track'], m['artist'], m['album']);
        if (track != null) liked.add(track);
      }
      for (final a in (json['albums'] as List? ?? const [])) {
        final m = (a as Map).cast<String, Object?>();
        final title = m['album'] as String?;
        if (title == null) continue;
        final artist = m['artist'] as String?;
        albums.add(RemoteAlbum(
          id: _idFromUri(m['uri'], 'album'),
          title: title,
          artists: [if (artist != null) RemoteArtist(name: artist)],
        ));
      }
      for (final a in (json['artists'] as List? ?? const [])) {
        final m = (a as Map).cast<String, Object?>();
        final name = m['name'] as String?;
        if (name != null) artists.add(RemoteArtist(id: _idFromUri(m['uri'], 'artist'), name: name));
      }
    }

    final playlistFiles = files.keys.where((k) => k.startsWith('Playlist')).toList()..sort();
    for (final key in playlistFiles) {
      final json = (jsonDecode(files[key]!) as Map).cast<String, Object?>();
      for (final p in (json['playlists'] as List? ?? const [])) {
        final m = (p as Map).cast<String, Object?>();
        final name = (m['name'] as String?) ?? '(ohne Namen)';
        final entries = <RemoteEntry<RemoteTrack>>[];
        for (final item in (m['items'] as List? ?? const [])) {
          final i = (item as Map).cast<String, Object?>();
          final t = (i['track'] as Map?)?.cast<String, Object?>();
          if (t == null) continue; // Podcast-Folge, lokale Datei, Hörbuch
          final track = _track(t['trackUri'], t['trackName'], t['artistName'], t['albumName']);
          if (track != null) {
            entries.add(RemoteEntry(track, DateTime.tryParse((i['addedDate'] as String?) ?? '')));
          }
        }
        playlists.add((
          RemotePlaylist(
            service: exportPlaylistService,
            id: name,
            name: name,
            description: m['description'] as String?,
            // Änderungsdatum + Anzahl als Snapshot: unverändert → nicht neu schreiben.
            snapshot: '${m['lastModifiedDate']}#${entries.length}',
          ),
          entries,
        ));
      }
    }

    return SpotifyExportData(likedTracks: liked, albums: albums, artists: artists, playlists: playlists);
  }

  static RemoteTrack? _track(Object? uri, Object? title, Object? artist, Object? album) {
    final id = _idFromUri(uri, 'track');
    if (id == null || title is! String) return null;
    return RemoteTrack(
      service: SpotifyConfig.service,
      id: id,
      title: title,
      artists: [if (artist is String) RemoteArtist(name: artist)],
      album: album is String
          ? RemoteAlbum(title: album, artists: [if (artist is String) RemoteArtist(name: artist)])
          : null,
    );
  }

  /// `spotify:track:abc` → `abc` (nur wenn der Typ passt).
  static String? _idFromUri(Object? uri, String type) {
    if (uri is! String) return null;
    final parts = uri.split(':');
    if (parts.length != 3 || parts[0] != 'spotify' || parts[1] != type) return null;
    return parts[2];
  }
}
