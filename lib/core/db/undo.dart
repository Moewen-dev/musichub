import 'dart:convert';

import 'app_database.dart';
import 'synced_writer.dart';

/// Sammelt während einer Aktion, wie sie sich umkehren lässt.
///
/// [SyncedWriter] meldet jede Änderung automatisch, solange ein Recorder an
/// der Datenbank hängt ([AppDatabase.undoRecorder]). Direkte SQL-Änderungen
/// (Tabellen ohne `id`) meldet der Aufrufer selbst über [raw].
class UndoRecorder {
  final steps = <Map<String, Object?>>[];

  void update(String table, String id, Map<String, Object?> oldValues) =>
      steps.add({'op': 'update', 'table': table, 'id': id, 'old': oldValues});

  void insert(String table, String id) => steps.add({'op': 'insert', 'table': table, 'id': id});

  /// [sql] mit [args] stellt den alten Zustand wieder her.
  void raw(String sql, List<Object?> args) => steps.add({'op': 'raw', 'sql': sql, 'args': args});
}

class UndoEntry {
  const UndoEntry(this.id, this.label, this.time);
  final String id;
  final String label;
  final DateTime time;
}

/// Rückgängig machen von Bearbeitungen (Tabelle `undo_log`).
///
/// Umgekehrt wird über normale Änderungen, nicht durch Löschen von Zeilen.
/// Für den Geräte-Sync ist ein Rückgängig also einfach eine weitere Änderung.
class UndoLog {
  UndoLog(this.db, {this.keep = 50, DateTime Function()? now})
      : _synced = SyncedWriter(db, now: now),
        _now = now ?? DateTime.now;

  final AppDatabase db;
  final int keep;
  final SyncedWriter _synced;
  final DateTime Function() _now;

  /// Führt [action] in einer Transaktion aus und merkt sich, wie sie
  /// umzukehren ist. Verschachtelte Aufrufe gehören zum äußeren Eintrag.
  T record<T>(String label, T Function() action) {
    if (db.undoRecorder != null) return action();
    final recorder = UndoRecorder();
    db.undoRecorder = recorder;
    try {
      return db.transaction(() {
        final result = action();
        if (recorder.steps.isNotEmpty) {
          db.raw.execute(
            'INSERT INTO undo_log (id, action, before_json, after_json, ts) VALUES (?, ?, ?, NULL, ?)',
            [db.ids.generate(), label, jsonEncode(recorder.steps), _now().millisecondsSinceEpoch],
          );
          db.raw.execute(
            'DELETE FROM undo_log WHERE id NOT IN (SELECT id FROM undo_log ORDER BY ts DESC, id DESC LIMIT ?)',
            [keep],
          );
        }
        return result;
      });
    } finally {
      db.undoRecorder = null;
    }
  }

  UndoEntry? get last {
    final rows = db.raw.select('SELECT id, action, ts FROM undo_log ORDER BY ts DESC, id DESC LIMIT 1');
    if (rows.isEmpty) return null;
    final r = rows.first;
    return UndoEntry(r['id'] as String, r['action'] as String, DateTime.fromMillisecondsSinceEpoch(r['ts'] as int));
  }

  /// Macht die letzte Aktion rückgängig. Gibt ihre Bezeichnung zurück,
  /// `null` wenn es nichts rückgängig zu machen gibt.
  String? undoLast() {
    final entry = last;
    if (entry == null) return null;
    db.transaction(() {
      final json = db.raw.select('SELECT before_json FROM undo_log WHERE id = ?', [entry.id]).first['before_json'];
      final steps = (jsonDecode(json as String) as List).cast<Map<String, Object?>>();
      for (final step in steps.reversed) {
        switch (step['op']) {
          case 'update':
            _synced.update(step['table']! as String, step['id']! as String,
                (step['old']! as Map).cast<String, Object?>());
          case 'insert':
            _synced.update(step['table']! as String, step['id']! as String, {'deleted_at': _synced.nowMs});
          case 'raw':
            db.raw.execute(step['sql']! as String, (step['args']! as List).cast<Object?>());
        }
      }
      db.raw.execute('DELETE FROM undo_log WHERE id = ?', [entry.id]);
    });
    return entry.label;
  }
}
