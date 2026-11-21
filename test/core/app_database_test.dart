import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/db/migrations.dart';

void main() {
  test('Migrationen laufen auf die neueste Version', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    expect(db.schemaVersion, migrations.length);
  });

  test('alle erwarteten Tabellen existieren', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final tables = db.raw
        .select("SELECT name FROM sqlite_master WHERE type IN ('table')")
        .map((r) => r['name'] as String)
        .toSet();
    expect(
      tables,
      containsAll([
        'meta', 'device', 'artist', 'album', 'track', 'track_artist',
        'track_fts', 'service_track', 'match', 'folder', 'playlist',
        'playlist_item', 'tag', 'track_tag', 'playlist_tag', 'library_item',
        'sync_target', 'sync_run', 'play_event', 'audio_source_map', 'job',
        'undo_log', 'change_log',
      ]),
    );
  });

  test('FTS5 ist verfügbar und findet ohne Akzente', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    db.raw.execute(
      'INSERT INTO track_fts (track_id, title, artists, album) VALUES (?, ?, ?, ?)',
      ['t1', 'Déjà Vu', 'Beyoncé', 'B\'Day'],
    );
    final hits = db.raw.select(
      "SELECT track_id FROM track_fts WHERE track_fts MATCH 'beyonce deja'",
    );
    expect(hits.map((r) => r['track_id']), ['t1']);
  });

  test('Fremdschlüssel werden geprüft', () {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    expect(
      () => db.raw.execute(
        "INSERT INTO playlist_item (id, playlist_id, track_id, sort_key, added_at, created_at, updated_at, hlc) "
        "VALUES ('i', 'gibt-es-nicht', 'auch-nicht', 'a0', 0, 0, 0, 'x')",
      ),
      throwsA(anything),
    );
  });

  test('fehlgeschlagene Migration wird vollständig zurückgerollt', () {
    final broken = [...migrations, 'CREATE TABLE ok (x INTEGER); KAPUTT;'];
    expect(() => AppDatabase.inMemory(migrations: broken), throwsA(anything));
  });

  test('Geräte-ID bleibt über Neustarts gleich, HLC läuft weiter', () {
    final dir = Directory.systemTemp.createTempSync('musichub_test_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}${Platform.pathSeparator}test.db';

    final first = AppDatabase.open(path);
    final id = first.deviceId;
    final hlc1 = first.recordChange(entity: 'playlist', entityId: 'p1', op: 'insert');
    first.close();

    final second = AppDatabase.open(path);
    addTearDown(second.close);
    expect(second.deviceId, id);
    final hlc2 = second.recordChange(entity: 'playlist', entityId: 'p1', op: 'update');
    expect(hlc2 > hlc1, isTrue);
  });

  test('neuere Schema-Version als bekannt wird abgelehnt', () {
    final dir = Directory.systemTemp.createTempSync('musichub_test_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}${Platform.pathSeparator}test.db';

    final db = AppDatabase.open(path);
    db.raw.userVersion = migrations.length + 5;
    db.close();

    expect(() => AppDatabase.open(path), throwsStateError);
  });
}
