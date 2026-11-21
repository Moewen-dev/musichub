import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/jobs/job_queue.dart';

void main() {
  late AppDatabase db;
  late JobQueue queue;

  setUp(() {
    db = AppDatabase.inMemory();
    queue = JobQueue(db)..start();
  });
  tearDown(() {
    queue.dispose();
    db.close();
  });

  test('führt Jobs aus und meldet Fortschritt', () async {
    final updates = <JobUpdate>[];
    queue.updates.listen(updates.add);
    queue.register('zaehlen', (ctx) async {
      for (var i = 1; i <= 4; i++) {
        await Future<void>.delayed(Duration.zero);
        ctx.progress(i / 4, 'Schritt $i');
      }
    });

    final id = queue.enqueue('zaehlen', {'n': 4});
    await queue.idle();

    expect(queue.status(id)!.status, JobStatus.done);
    expect(queue.status(id)!.progress, 1.0);

    // Stream-Ereignisse werden asynchron zugestellt.
    await Future<void>.delayed(Duration.zero);
    expect(updates.map((u) => u.status).first, JobStatus.queued);
    expect(updates.map((u) => u.status).last, JobStatus.done);
    expect(updates.where((u) => u.message != null).map((u) => u.message),
        ['Schritt 1', 'Schritt 2', 'Schritt 3', 'Schritt 4']);
  });

  test('Payload kommt beim Handler an', () async {
    Object? seen;
    queue.register('echo', (ctx) async => seen = ctx.payload['wert']);
    queue.enqueue('echo', {'wert': 'hallo'});
    await queue.idle();
    expect(seen, 'hallo');
  });

  test('Fehler im Handler → failed mit Fehlertext, Queue läuft weiter', () async {
    queue.register('kaputt', (ctx) async => throw StateError('Boom'));
    var ranAfter = false;
    queue.register('danach', (ctx) async => ranAfter = true);

    final bad = queue.enqueue('kaputt');
    queue.enqueue('danach');
    await queue.idle();

    expect(queue.status(bad)!.status, JobStatus.failed);
    expect(queue.status(bad)!.error, contains('Boom'));
    expect(ranAfter, isTrue);
  });

  test('Jobs laufen nacheinander in Reihenfolge (concurrency 1)', () async {
    final order = <int>[];
    queue.register('nr', (ctx) async {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      order.add(ctx.payload['i']! as int);
    });
    for (var i = 0; i < 5; i++) {
      queue.enqueue('nr', {'i': i});
    }
    await queue.idle();
    expect(order, [0, 1, 2, 3, 4]);
  });

  test('laufenden Job kooperativ abbrechen', () async {
    final started = Completer<void>();
    queue.register('lang', (ctx) async {
      started.complete();
      while (true) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
        ctx.throwIfCancelled();
      }
    });
    final id = queue.enqueue('lang');
    await started.future;
    queue.cancel(id);
    await queue.idle();
    expect(queue.status(id)!.status, JobStatus.cancelled);
  });

  test('wartenden Job abbrechen', () async {
    final gate = Completer<void>();
    queue.register('blockiert', (ctx) => gate.future);
    queue.register('wartet', (ctx) async {});
    queue.enqueue('blockiert');
    final waiting = queue.enqueue('wartet');
    queue.cancel(waiting);
    gate.complete();
    await queue.idle();
    expect(queue.status(waiting)!.status, JobStatus.cancelled);
  });

  test('Jobs ohne Handler bleiben in der Warteschlange', () async {
    final id = queue.enqueue('unbekannt');
    await queue.idle();
    expect(queue.status(id)!.status, JobStatus.queued);

    var ran = false;
    queue.register('unbekannt', (ctx) async => ran = true);
    await queue.idle();
    expect(ran, isTrue);
  });

  test('nach Neustart: unterbrochener Job läuft ab Checkpoint weiter', () async {
    final dir = Directory.systemTemp.createTempSync('musichub_jobs_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}${Platform.pathSeparator}jobs.db';

    // 1. Lauf: Job speichert Checkpoint und „stürzt ab“ (bleibt hängen).
    final db1 = AppDatabase.open(path);
    final q1 = JobQueue(db1)..start();
    final checkpointed = Completer<void>();
    q1.register('import', (ctx) async {
      ctx.checkpoint({'offset': 150});
      ctx.progress(0.5);
      checkpointed.complete();
      await Completer<void>().future; // hängt für immer
    });
    final id = q1.enqueue('import', {'quelle': 'spotify'});
    await checkpointed.future;
    q1.dispose(); // App wird beendet, Job steht noch auf 'running'
    db1.close();

    // 2. Lauf: Job wird fortgesetzt und bekommt den Checkpoint.
    final db2 = AppDatabase.open(path);
    addTearDown(db2.close);
    final q2 = JobQueue(db2);
    addTearDown(q2.dispose);
    Map<String, Object?>? resumed;
    Object? quelle;
    q2.register('import', (ctx) async {
      resumed = ctx.resumeState;
      quelle = ctx.payload['quelle'];
    });
    q2.start();
    await q2.idle();

    expect(resumed, {'offset': 150});
    expect(quelle, 'spotify');
    expect(q2.status(id)!.status, JobStatus.done);
  });
}
