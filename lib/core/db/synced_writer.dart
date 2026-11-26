import 'dart:convert';

import 'app_database.dart';

/// Schreibt in synchronisierbare Tabellen: setzt `id`, Zeitstempel und HLC
/// und protokolliert jede Änderung im `change_log` (Geräte-Sync, Phase 3).
class SyncedWriter {
  SyncedWriter(this.db, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _now;

  int get nowMs => _now().millisecondsSinceEpoch;

  /// Legt eine Zeile an und gibt ihre ID zurück. Mit [orIgnore] wird bei
  /// einem Konflikt (Unique-Index) nichts geschrieben und nichts protokolliert.
  String insert(String table, Map<String, Object?> fields, {bool orIgnore = false}) {
    final id = db.ids.generate();
    final now = nowMs;
    final hlc = db.clock.now().pack();
    final all = {...fields, 'id': id, 'created_at': now, 'updated_at': now, 'hlc': hlc};
    final columns = all.keys.join(', ');
    final marks = List.filled(all.length, '?').join(', ');
    db.raw.execute(
      'INSERT ${orIgnore ? 'OR IGNORE ' : ''}INTO $table ($columns) VALUES ($marks)',
      all.values.toList(),
    );
    if (db.raw.updatedRows > 0) {
      _log(table, id, 'insert', fields, hlc);
      db.undoRecorder?.insert(table, id);
    }
    return id;
  }

  void update(String table, String id, Map<String, Object?> fields) {
    final recorder = db.undoRecorder;
    if (recorder != null && fields.isNotEmpty) {
      final old = db.raw.select('SELECT ${fields.keys.join(', ')} FROM $table WHERE id = ?', [id]);
      if (old.isNotEmpty) recorder.update(table, id, Map.of(old.first));
    }
    final hlc = db.clock.now().pack();
    final sets = fields.keys.map((k) => '$k = ?').join(', ');
    db.raw.execute(
      'UPDATE $table SET $sets, updated_at = ?, hlc = ? WHERE id = ?',
      [...fields.values, nowMs, hlc, id],
    );
    final op = fields.containsKey('deleted_at') && fields['deleted_at'] != null ? 'delete' : 'update';
    _log(table, id, op, fields, hlc);
  }

  void _log(String table, String id, String op, Map<String, Object?> fields, String hlc) {
    db.raw.execute(
      'INSERT INTO change_log (entity, entity_id, op, changed_fields_json, hlc, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [table, id, op, jsonEncode(fields.keys.toList()), hlc, db.deviceId],
    );
  }
}
