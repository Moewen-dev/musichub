import 'dart:io';

import 'app_database.dart';

/// Erstellt konsistente Kopien der Datenbank per `VACUUM INTO`.
///
/// Funktioniert auch bei laufender App (WAL-Modus). Alte Backups werden
/// gelöscht, sodass höchstens [keep] Dateien übrig bleiben.
class BackupService {
  BackupService(this.db, {required this.directory, this.keep = 10, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final AppDatabase db;
  final Directory directory;
  final int keep;
  final DateTime Function() _now;

  static final _reasonPattern = RegExp(r'^[a-z0-9-]{1,32}$');

  /// Erstellt ein Backup. [reason] landet im Dateinamen (z. B. `manuell`,
  /// `vor-sync`).
  File create({String reason = 'manuell'}) {
    if (!_reasonPattern.hasMatch(reason)) {
      throw ArgumentError.value(reason, 'reason', 'nur a-z, 0-9 und -');
    }
    directory.createSync(recursive: true);
    final stamp = _timestamp(_now());
    var file = File(_join('musichub-$stamp-$reason.db'));
    for (var i = 2; file.existsSync(); i++) {
      file = File(_join('musichub-$stamp-$reason-$i.db'));
    }
    db.raw.execute('VACUUM INTO ?', [file.path]);
    _prune();
    return file;
  }

  /// Vorhandene Backups, neuestes zuerst.
  List<File> list() {
    if (!directory.existsSync()) return [];
    final files = directory
        .listSync()
        .whereType<File>()
        .where((f) => _name(f).startsWith('musichub-') && f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => _name(b).compareTo(_name(a)));
    return files;
  }

  void _prune() {
    final files = list();
    for (final old in files.skip(keep)) {
      old.deleteSync();
    }
  }

  String _join(String name) => '${directory.path}${Platform.pathSeparator}$name';

  static String _name(File f) => f.uri.pathSegments.last;

  static String _timestamp(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }
}
