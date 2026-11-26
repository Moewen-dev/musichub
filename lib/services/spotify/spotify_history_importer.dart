import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../core/db/app_database.dart';
import '../../core/history/history_store.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/log/app_logger.dart';
import 'spotify_export_importer.dart' show SpotifyExportException;

/// Importiert die Spotify-Hörhistorie (Pflichtenheft 3.3).
///
/// Akzeptiert ZIP-Archive und einzelne JSON-Dateien:
/// - „Erweiterte Streaming-Historie“: `Streaming_History_Audio_*.json`,
///   ältere Fassung `endsong_*.json` (so auch bei stats.fm hochgeladen)
/// - „Kontodaten“: `StreamingHistory_music_*.json` / `StreamingHistory*.json`
///   (nur letztes Jahr, ohne Track-ID, minutengenau)
///
/// Podcasts, Hörbücher und Videos werden übersprungen.
class SpotifyHistoryImporter {
  SpotifyHistoryImporter({required this.db, AppLogger? logger, this.useIsolate = true})
      : _logger = logger ?? AppLogger.silent;

  static const jobType = 'spotify.history_import';

  final AppDatabase db;
  final AppLogger _logger;
  final bool useIsolate;

  Future<void> run(JobContext ctx) async {
    final paths = (ctx.payload['paths'] as List? ?? const []).cast<String>();
    if (paths.isEmpty) throw SpotifyExportException('Keine Datei angegeben');

    ctx.progress(0.02, 'Hörhistorie wird gelesen …');
    final records = useIsolate ? await Isolate.run(() => parsePaths(paths)) : parsePaths(paths);
    if (records.isEmpty) {
      throw SpotifyExportException(
        'Keine Hörhistorie gefunden. Erwartet werden Dateien wie '
        '„Streaming_History_Audio_….json“, „endsong_….json“ oder „StreamingHistory….json“.',
      );
    }
    ctx.throwIfCancelled();

    final store = HistoryStore(db);
    final linker = TrackLinker(db);
    const chunk = 2000;
    var added = 0;
    for (var i = 0; i < records.length; i += chunk) {
      ctx.throwIfCancelled();
      added += store.insert(HistoryStore.spotify, records.skip(i).take(chunk), linker);
      final done = (i + chunk).clamp(0, records.length);
      ctx.progress(0.05 + 0.85 * done / records.length, 'Wiedergaben: $done von ${records.length}');
      await Future<void>.delayed(Duration.zero);
    }

    ctx.progress(0.92, 'Songs zuordnen …');
    final linked = store.relink(linker);
    final duplicates = store.markDuplicates();
    ctx.progress(1, 'Hörhistorie importiert');
    _logger.info(
      'history',
      'Spotify-Historie: ${records.length} gelesen, $added neu, $linked nachträglich zugeordnet, '
          '$duplicates doppelte markiert',
    );
  }

  // ── Parser ───────────────────────────────────────────────────────────────

  static final _extended = RegExp(r'^(Streaming_History_Audio_.*|endsong_\d+)\.json$', caseSensitive: false);
  static final _account = RegExp(r'^StreamingHistory(_music_)?\d*\.json$', caseSensitive: false);

  static bool isHistoryFile(String name) => _extended.hasMatch(name) || _account.hasMatch(name);

  /// Liest ZIP-Archive und JSON-Dateien. Sind erweiterte Dateien dabei,
  /// werden die Kontodaten-Dateien ignoriert (sie wären nur eine ungenauere
  /// Kopie desselben Zeitraums).
  static List<PlayRecord> parsePaths(List<String> paths) {
    final files = <String, String>{};
    for (final path in paths) {
      final bytes = File(path).readAsBytesSync();
      if (path.toLowerCase().endsWith('.zip')) {
        files.addAll(_unzip(bytes));
      } else {
        files[path.split(RegExp(r'[\\/]')).last] = utf8.decode(bytes, allowMalformed: true);
      }
    }
    return parseFiles(files);
  }

  static Map<String, String> _unzip(Uint8List bytes) {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw SpotifyExportException('Die Datei ist kein gültiges ZIP-Archiv.');
    }
    return {
      for (final f in archive.files)
        if (f.isFile && isHistoryFile(f.name.split('/').last))
          f.name.split('/').last: utf8.decode(f.readBytes() ?? Uint8List(0), allowMalformed: true),
    };
  }

  /// [files]: Dateiname → JSON-Inhalt. Unbekannte Dateien werden ignoriert.
  static List<PlayRecord> parseFiles(Map<String, String> files) {
    final hasExtended = files.keys.any(_extended.hasMatch);
    final out = <PlayRecord>[];
    for (final name in files.keys.toList()..sort()) {
      final extended = _extended.hasMatch(name);
      if (!extended && (hasExtended || !_account.hasMatch(name))) continue;
      final Object? json;
      try {
        json = jsonDecode(files[name]!);
      } on FormatException {
        throw SpotifyExportException('$name ist keine gültige JSON-Datei.');
      }
      if (json is! List) continue;
      for (final e in json) {
        if (e is! Map) continue;
        final r = extended ? _extendedRecord(e.cast()) : _accountRecord(e.cast());
        if (r != null) out.add(r);
      }
    }
    out.sort((a, b) => a.ts.compareTo(b.ts));
    return out;
  }

  static PlayRecord? _extendedRecord(Map<String, Object?> m) {
    final title = m['master_metadata_track_name'];
    final artist = m['master_metadata_album_artist_name'];
    final ts = DateTime.tryParse(m['ts'] as String? ?? '');
    if (title is! String || artist is! String || ts == null) return null; // Podcast, Hörbuch
    final uri = m['spotify_track_uri'] as String?;
    return PlayRecord(
      ts: ts.toUtc(),
      msPlayed: (m['ms_played'] as num?)?.toInt() ?? 0,
      title: title,
      artist: artist,
      album: m['master_metadata_album_album_name'] as String?,
      spotifyTrackId: uri != null && uri.startsWith('spotify:track:') ? uri.substring(14) : null,
      platform: m['platform'] as String?,
      skipped: m['skipped'] as bool?,
      reasonStart: m['reason_start'] as String?,
      reasonEnd: m['reason_end'] as String?,
    );
  }

  static PlayRecord? _accountRecord(Map<String, Object?> m) {
    final title = m['trackName'];
    final artist = m['artistName'];
    final end = m['endTime'];
    if (title is! String || artist is! String || end is! String) return null;
    // „2023-01-01 12:00“, UTC.
    final ts = DateTime.tryParse('${end.trim().replaceFirst(' ', 'T')}Z');
    if (ts == null || title.isEmpty || artist == 'Unknown Artist') return null;
    return PlayRecord(ts: ts, msPlayed: (m['msPlayed'] as num?)?.toInt() ?? 0, title: title, artist: artist);
  }
}
