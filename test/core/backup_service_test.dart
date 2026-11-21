import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/db/backup_service.dart';

void main() {
  late Directory dir;
  late AppDatabase db;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('musichub_backup_');
    db = AppDatabase.open('${dir.path}${Platform.pathSeparator}live.db');
  });

  tearDown(() {
    db.close();
    dir.deleteSync(recursive: true);
  });

  test('Backup ist eine vollständige, lesbare Datenbank', () {
    db.setMeta('probe', 'hallo');
    final backups = BackupService(db, directory: Directory('${dir.path}${Platform.pathSeparator}backups'));

    final file = backups.create(reason: 'vor-sync');
    expect(file.existsSync(), isTrue);
    expect(file.path, endsWith('-vor-sync.db'));

    final copy = AppDatabase.open(file.path);
    addTearDown(copy.close);
    expect(copy.getMeta('probe'), 'hallo');
    expect(copy.deviceId, db.deviceId);
  });

  test('behält nur die neuesten Backups', () {
    var t = DateTime(2026, 11, 21, 10);
    final backups = BackupService(
      db,
      directory: Directory('${dir.path}${Platform.pathSeparator}backups'),
      keep: 3,
      now: () => t = t.add(const Duration(minutes: 1)),
    );
    for (var i = 0; i < 5; i++) {
      backups.create();
    }
    final names = backups.list().map((f) => f.uri.pathSegments.last).toList();
    expect(names, [
      'musichub-20261121-100500-manuell.db',
      'musichub-20261121-100400-manuell.db',
      'musichub-20261121-100300-manuell.db',
    ]);
  });

  test('lehnt unsichere Dateinamen ab', () {
    final backups = BackupService(db, directory: dir);
    expect(() => backups.create(reason: '../x'), throwsArgumentError);
  });
}
