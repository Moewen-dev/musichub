import 'dart:io';

import '../core/db/app_database.dart';
import '../core/log/app_logger.dart';
import 'app_info.dart';

/// Baut den „Fehlerbericht“ für Freunde & Familie (Pflichtenheft Kap. 12):
/// App- und Systemangaben, Zustand der Datenbank, die letzten fehlgeschlagenen
/// Jobs und das Protokoll, ohne persönliche Daten.
class ErrorReport {
  ErrorReport({
    required this.db,
    this.logDirectory,
    this.personalNames = const [],
    this.connections = const {},
    String? homeDirectory,
    DateTime Function()? now,
    this.maxLogChars = 400 * 1024,
  })  : homeDirectory = homeDirectory ?? Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'],
        _now = now ?? DateTime.now;

  final AppDatabase db;
  final Directory? logDirectory;

  /// Nutzernamen bei Spotify/Tidal/Last.fm: werden durch `<Nutzer>` ersetzt.
  final List<String> personalNames;

  /// Dienst → Zustand („verbunden“, „nicht eingerichtet“ …).
  final Map<String, String> connections;
  final String? homeDirectory;
  final int maxLogChars;
  final DateTime Function() _now;

  String suggestedFileName() {
    final d = _now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'musichub-fehlerbericht-${d.year}-${two(d.month)}-${two(d.day)}.txt';
  }

  String build() {
    final out = StringBuffer()
      ..writeln('MusicHub-Fehlerbericht')
      ..writeln('Erstellt: ${_now().toIso8601String()}')
      ..writeln('Enthält keine Anmeldedaten, Nutzernamen, Song- oder Playlistnamen.')
      ..writeln()
      ..writeln('== System ==')
      ..writeln('App-Version: $appVersion')
      ..writeln('Betriebssystem: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
      ..writeln('Dart: ${Platform.version.split(' ').first}')
      ..writeln('Sprache: ${Platform.localeName}')
      ..writeln()
      ..writeln('== Dienste ==');
    for (final e in connections.entries) {
      out.writeln('${e.key}: ${e.value}');
    }
    out
      ..writeln()
      ..writeln('== Datenbank ==')
      ..writeln('Schema-Version: ${db.schemaVersion}');
    for (final (label, sql) in const [
      ('Songs', 'SELECT count(*) n FROM track WHERE deleted_at IS NULL'),
      ('Playlists', 'SELECT count(*) n FROM playlist WHERE deleted_at IS NULL'),
      ('Dienst-Einträge', 'SELECT count(*) n FROM service_track'),
      ('Wiedergaben', 'SELECT count(*) n FROM play_event WHERE deleted_at IS NULL'),
      ('Sync-Ziele', 'SELECT count(*) n FROM sync_target WHERE deleted_at IS NULL'),
    ]) {
      out.writeln('$label: ${_count(sql)}');
    }
    out
      ..writeln()
      ..writeln('== Letzte Jobs ==');
    final jobs = db.raw.select(
      'SELECT type, status, progress, error, updated_at FROM job ORDER BY updated_at DESC LIMIT 20',
    );
    if (jobs.isEmpty) out.writeln('(keine)');
    for (final j in jobs) {
      final at = DateTime.fromMillisecondsSinceEpoch(j['updated_at'] as int).toIso8601String();
      final progress = ((j['progress'] as num) * 100).round();
      out.writeln('$at  ${j['type']}  ${j['status']} ($progress %)${j['error'] == null ? '' : '  ${j['error']}'}');
    }
    out
      ..writeln()
      ..writeln('== Protokoll ==')
      ..write(_logs());
    return anonymize(out.toString());
  }

  int _count(String sql) {
    try {
      return db.raw.select(sql).first['n'] as int;
    } on Object {
      return -1;
    }
  }

  /// Neueste Protokolldateien, von alt nach neu, höchstens [maxLogChars].
  String _logs() {
    final dir = logDirectory;
    if (dir == null || !dir.existsSync()) return '(kein Protokoll)\n';
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => RegExp(r'musichub(\.\d+)?\.log$').hasMatch(f.path))
        .toList()
      ..sort((a, b) => _index(b).compareTo(_index(a)));
    final text = StringBuffer();
    for (final f in files) {
      try {
        text.write(f.readAsStringSync());
      } on FileSystemException {
        // Datei gerade rotiert: überspringen.
      }
    }
    final all = text.toString();
    if (all.length <= maxLogChars) return all;
    final cut = all.substring(all.length - maxLogChars);
    final firstLine = cut.indexOf('\n');
    return '[… ältere Einträge gekürzt]\n${firstLine < 0 ? cut : cut.substring(firstLine + 1)}';
  }

  static int _index(File f) => int.tryParse(RegExp(r'\.(\d+)\.log$').firstMatch(f.path)?[1] ?? '0') ?? 0;

  static final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+');
  static final _hexId = RegExp(r'\b[0-9a-fA-F]{32}\b');
  static final _account = RegExp(r'(Konto )\S+');
  static final _quotedName = RegExp(r'''((?:Playlist|Song|Titel|Album|Künstler) )(["„“'])[^"“”'\n]*["“”']''');
  static final _skippedList = RegExp(r'(übersprungen: ).*');
  static final _queryParams = RegExp(r'((?:api_key|user|username|client_id)=)[^&\s]+', caseSensitive: false);

  /// Entfernt alles Persönliche, das im Protokoll stehen kann.
  String anonymize(String text) {
    var t = AppLogger.mask(text);
    final home = homeDirectory;
    if (home != null && home.length > 3) {
      t = t.replaceAll(home, '~');
      t = t.replaceAll(home.replaceAll(r'\', '/'), '~');
    }
    for (final name in personalNames) {
      if (name.trim().length >= 2) t = t.replaceAll(name, '<Nutzer>');
    }
    return t
        .replaceAll(_email, '<E-Mail>')
        .replaceAll(_hexId, '<ID>')
        .replaceAllMapped(_account, (m) => '${m[1]}<Konto>')
        .replaceAllMapped(_quotedName, (m) => '${m[1]}„…“')
        .replaceAllMapped(_skippedList, (m) => '${m[1]}…')
        .replaceAllMapped(_queryParams, (m) => '${m[1]}***');
  }
}
