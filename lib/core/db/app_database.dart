import 'package:sqlite3/sqlite3.dart';

import '../ids/uuid_v7.dart';
import '../sync/hlc.dart';
import 'migrations.dart';
import 'undo.dart';

/// Zentrale Datenbank der App. Reines Dart, kein Flutter-Import.
class AppDatabase {
  AppDatabase._(this.raw, {List<String> migrations = migrations}) {
    _configure();
    _migrate(migrations);
    deviceId = _ensureDeviceId();
    clock = HlcClock(deviceId, last: _loadLastHlc());
  }

  /// Öffnet (oder erstellt) die Datenbankdatei unter [path].
  factory AppDatabase.open(String path) => _guarded(sqlite3.open(path), migrations);

  /// Datenbank im Arbeitsspeicher, für Tests.
  factory AppDatabase.inMemory({List<String> migrations = migrations}) =>
      _guarded(sqlite3.openInMemory(), migrations);

  /// Schließt die Verbindung, falls Einrichtung oder Migration scheitert,
  /// damit die Datei nicht gesperrt bleibt.
  static AppDatabase _guarded(Database raw, List<String> steps) {
    try {
      return AppDatabase._(raw, migrations: steps);
    } catch (_) {
      raw.close();
      rethrow;
    }
  }

  final Database raw;
  final UuidV7 ids = UuidV7();
  late final String deviceId;
  late final HlcClock clock;

  /// Gesetzt, während [UndoLog.record] läuft: [SyncedWriter] meldet dann
  /// jede Änderung, damit sie sich rückgängig machen lässt.
  UndoRecorder? undoRecorder;

  int get schemaVersion => raw.userVersion;

  void _configure() {
    raw.execute('PRAGMA journal_mode = WAL;');
    raw.execute('PRAGMA foreign_keys = ON;');
    raw.execute('PRAGMA synchronous = NORMAL;');
  }

  void _migrate(List<String> steps) {
    final current = raw.userVersion;
    if (current > steps.length) {
      throw StateError(
        'Datenbank hat Schema-Version $current, diese App kennt nur '
        'bis ${steps.length}. Bitte die App aktualisieren.',
      );
    }
    for (var version = current; version < steps.length; version++) {
      transaction(() {
        raw.execute(steps[version]);
        raw.userVersion = version + 1;
      });
    }
  }

  String _ensureDeviceId() {
    final existing = getMeta('device_id');
    if (existing != null) return existing;
    final id = ids.generate();
    transaction(() {
      setMeta('device_id', id);
      raw.execute(
        'INSERT INTO device (id, name, created_at) VALUES (?, ?, ?)',
        [id, 'Dieses Gerät', DateTime.now().millisecondsSinceEpoch],
      );
    });
    return id;
  }

  Hlc? _loadLastHlc() {
    final rows = raw.select('SELECT MAX(hlc) AS hlc FROM change_log');
    final value = rows.first['hlc'] as String?;
    return value == null ? null : Hlc.parse(value);
  }

  String? getMeta(String key) {
    final rows = raw.select('SELECT value FROM meta WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setMeta(String key, String value) {
    raw.execute(
      'INSERT INTO meta (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value],
    );
  }

  /// Führt [action] in einer Transaktion aus. Verschachtelte Aufrufe laufen
  /// in der äußeren Transaktion mit.
  T transaction<T>(T Function() action) {
    if (!raw.autocommit) return action();
    raw.execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      raw.execute('COMMIT');
      return result;
    } catch (_) {
      raw.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Protokolliert eine Änderung für den späteren Geräte-Sync und liefert
  /// den verwendeten HLC-Zeitstempel zurück.
  Hlc recordChange({
    required String entity,
    required String entityId,
    required String op,
    String? changedFieldsJson,
  }) {
    final hlc = clock.now();
    raw.execute(
      'INSERT INTO change_log (entity, entity_id, op, changed_fields_json, hlc, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [entity, entityId, op, changedFieldsJson, hlc.pack(), deviceId],
    );
    return hlc;
  }

  void close() => raw.close();
}
