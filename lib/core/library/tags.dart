import '../db/app_database.dart';
import '../db/synced_writer.dart';
import '../db/undo.dart';
import '../../l10n/l10n.dart';

class TagRow {
  const TagRow(this.id, this.name, this.color, this.trackCount);
  final String id;
  final String name;

  /// ARGB-Wert, siehe [TagEditor.palette].
  final int color;
  final int trackCount;
}

/// Eigene Schlagwörter für Songs (M5), z. B. „Workout“, „Chillig“.
/// Alle Änderungen lassen sich rückgängig machen.
class TagEditor {
  TagEditor(this.db, {DateTime Function()? now})
      : _synced = SyncedWriter(db, now: now),
        undo = UndoLog(db, now: now);

  final AppDatabase db;
  final SyncedWriter _synced;
  final UndoLog undo;

  /// Farben für neue Tags, der Reihe nach vergeben.
  static const palette = [
    0xFF42A5F5, 0xFF66BB6A, 0xFFFFA726, 0xFFAB47BC,
    0xFFEF5350, 0xFF26C6DA, 0xFFD4E157, 0xFF8D6E63,
  ];

  List<TagRow> tags() => [
        for (final r in db.raw.select('''
          SELECT g.id, g.name, g.color,
            (SELECT count(*) FROM track_tag tt JOIN track t ON t.id = tt.track_id
              WHERE tt.tag_id = g.id AND tt.deleted_at IS NULL AND t.deleted_at IS NULL) AS n
          FROM tag g WHERE g.deleted_at IS NULL ORDER BY g.name COLLATE NOCASE
        '''))
          TagRow(r['id'] as String, r['name'] as String, (r['color'] as int?) ?? palette.first, r['n'] as int),
      ];

  /// Tag-IDs eines Songs.
  Set<String> tagsOf(String trackId) => {
        for (final r in db.raw.select(
          'SELECT tt.tag_id FROM track_tag tt JOIN tag g ON g.id = tt.tag_id '
          'WHERE tt.track_id = ? AND tt.deleted_at IS NULL AND g.deleted_at IS NULL',
          [trackId],
        ))
          r['tag_id'] as String,
      };

  /// Legt einen Tag an. Gibt es den Namen schon (Groß/Klein egal), wird
  /// dessen ID zurückgegeben.
  String create(String name) {
    final clean = _name(name);
    final existing = db.raw.select(
      'SELECT id FROM tag WHERE name = ? COLLATE NOCASE AND deleted_at IS NULL',
      [clean],
    );
    if (existing.isNotEmpty) return existing.first['id'] as String;
    final count = db.raw.select('SELECT count(*) AS n FROM tag').first['n'] as int;
    return undo.record(L10n.current.undoTagCreated(clean),
        () => _synced.insert('tag', {'name': clean, 'color': palette[count % palette.length]}));
  }

  void rename(String tagId, String name) {
    final clean = _name(name);
    undo.record(L10n.current.undoTagRenamed, () => _synced.update('tag', tagId, {'name': clean}));
  }

  /// Löscht den Tag und entfernt ihn von allen Songs.
  void delete(String tagId) {
    undo.record(L10n.current.undoTagDeleted, () {
      final now = _synced.nowMs;
      for (final r in db.raw.select('SELECT id FROM track_tag WHERE tag_id = ? AND deleted_at IS NULL', [tagId])) {
        _synced.update('track_tag', r['id'] as String, {'deleted_at': now});
      }
      _synced.update('tag', tagId, {'deleted_at': now});
    });
  }

  /// Vergibt den Tag an alle [trackIds], die ihn noch nicht haben.
  /// Gibt die Zahl der neu getaggten Songs zurück.
  int tag(String tagId, Iterable<String> trackIds) {
    final ids = trackIds.toSet();
    return undo.record(L10n.current.undoTagAssigned(ids.length), () {
      var added = 0;
      for (final trackId in ids) {
        final rows = db.raw.select('SELECT id, deleted_at FROM track_tag WHERE track_id = ? AND tag_id = ?', [trackId, tagId]);
        if (rows.isEmpty) {
          _synced.insert('track_tag', {'track_id': trackId, 'tag_id': tagId});
          added++;
        } else if (rows.first['deleted_at'] != null) {
          _synced.update('track_tag', rows.first['id'] as String, {'deleted_at': null});
          added++;
        }
      }
      return added;
    });
  }

  void untag(String tagId, Iterable<String> trackIds) {
    final ids = trackIds.toSet();
    undo.record(L10n.current.undoTagRemoved(ids.length), () {
      final now = _synced.nowMs;
      for (final trackId in ids) {
        for (final r in db.raw.select(
          'SELECT id FROM track_tag WHERE track_id = ? AND tag_id = ? AND deleted_at IS NULL',
          [trackId, tagId],
        )) {
          _synced.update('track_tag', r['id'] as String, {'deleted_at': now});
        }
      }
    });
  }

  static String _name(String name) {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError.value(name, 'name', 'darf nicht leer sein');
    return clean;
  }
}
