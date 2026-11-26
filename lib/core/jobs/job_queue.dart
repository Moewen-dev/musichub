import 'dart:async';
import 'dart:convert';

import '../db/app_database.dart';
import '../log/app_logger.dart';

enum JobStatus { queued, running, paused, done, failed, cancelled }

/// Wird von [JobContext.throwIfCancelled] geworfen.
class JobCancelled implements Exception {
  const JobCancelled();
}

class JobUpdate {
  const JobUpdate({
    required this.id,
    required this.type,
    required this.status,
    required this.progress,
    this.message,
    this.error,
  });

  final String id;
  final String type;
  final JobStatus status;
  final double progress;
  final String? message;
  final String? error;

  @override
  String toString() => 'JobUpdate($type $id ${status.name} ${(progress * 100).round()}%)';
}

/// Wird an einen Job-Handler übergeben.
class JobContext {
  JobContext._(this.id, this.type, this.payload, this._queue);

  final String id;
  final String type;
  final Map<String, Object?> payload;
  final JobQueue _queue;

  bool get isCancelled => _queue._cancelRequested.contains(id);

  /// An sinnvollen Stellen aufrufen, damit Abbrechen schnell wirkt.
  void throwIfCancelled() {
    if (isCancelled) throw const JobCancelled();
  }

  /// Fortschritt 0.0–1.0, optional mit Statustext.
  void progress(double value, [String? message]) =>
      _queue._reportProgress(this, value.clamp(0.0, 1.0), message);

  /// Speichert einen Zwischenstand. Nach einem Neustart der App bekommt der
  /// Handler ihn über [resumeState] zurück und kann dort weitermachen.
  void checkpoint(Map<String, Object?> state) => _queue._checkpoint(this, state);

  Map<String, Object?>? get resumeState =>
      (payload[JobQueue._checkpointKey] as Map?)?.cast<String, Object?>();
}

typedef JobHandler = Future<void> Function(JobContext context);

/// Persistente Warteschlange für lange Vorgänge (Import, Matching, Sync).
///
/// Jobs liegen in der Tabelle `job`. Beim [start] werden Jobs, die beim
/// letzten Beenden noch liefen, wieder eingereiht.
///
/// Hinweis: Handler laufen im Haupt-Isolate, weil die SQLite-Verbindung nicht
/// zwischen Isolates geteilt werden kann. Rechenintensive Teile (Parser,
/// Matching) lagert der Handler selbst per `Isolate.run` aus.
class JobQueue {
  JobQueue(
    this.db, {
    this.concurrency = 1,
    AppLogger? logger,
    String Function(Object error, String jobType)? describeError,
  })  : _logger = logger ?? AppLogger.silent,
        _describe = describeError ?? _defaultDescribe;

  static String _defaultDescribe(Object e, String type) => e.toString();
  final String Function(Object error, String jobType) _describe;

  static const _checkpointKey = '_checkpoint';

  final AppDatabase db;
  final int concurrency;
  final AppLogger _logger;

  final _handlers = <String, JobHandler>{};
  final _running = <String>{};
  final _cancelRequested = <String>{};
  final _lastReported = <String, double>{};
  final _updates = StreamController<JobUpdate>.broadcast();
  bool _started = false;
  bool _disposed = false;
  Completer<void>? _idle;

  Stream<JobUpdate> get updates => _updates.stream;

  void register(String type, JobHandler handler) {
    _handlers[type] = handler;
    _pump();
  }

  /// Reiht einen Job ein und gibt seine ID zurück.
  String enqueue(String type, [Map<String, Object?> payload = const {}]) {
    final id = db.ids.generate();
    final now = _nowMs();
    db.raw.execute(
      'INSERT INTO job (id, type, payload_json, status, progress, created_at, updated_at) '
      'VALUES (?, ?, ?, ?, 0, ?, ?)',
      [id, type, jsonEncode(payload), JobStatus.queued.name, now, now],
    );
    _emit(JobUpdate(id: id, type: type, status: JobStatus.queued, progress: 0));
    _pump();
    return id;
  }

  /// Startet die Verarbeitung. Unterbrochene Jobs werden fortgesetzt.
  void start() {
    final resumed = db.raw.select(
      "SELECT id FROM job WHERE status = 'running'",
    );
    if (resumed.isNotEmpty) {
      db.raw.execute(
        "UPDATE job SET status = 'queued', updated_at = ? WHERE status = 'running'",
        [_nowMs()],
      );
      _logger.info('jobs', '${resumed.length} unterbrochene(r) Job(s) werden fortgesetzt');
    }
    _started = true;
    _pump();
  }

  /// Bricht einen Job ab (laufend: kooperativ über den Handler).
  void cancel(String id) {
    if (_running.contains(id)) {
      _cancelRequested.add(id);
      return;
    }
    final row = _row(id);
    if (row == null) return;
    if (row.status == JobStatus.queued || row.status == JobStatus.paused) {
      _setStatus(id, JobStatus.cancelled);
      _emit(JobUpdate(id: id, type: row.type, status: JobStatus.cancelled, progress: row.progress));
      _checkIdle();
    }
  }

  /// Aktueller Stand eines Jobs.
  JobUpdate? status(String id) {
    final row = _row(id);
    if (row == null) return null;
    return JobUpdate(
      id: id,
      type: row.type,
      status: row.status,
      progress: row.progress,
      error: row.error,
    );
  }

  /// Wartet, bis keine ausführbaren Jobs mehr anstehen (v. a. für Tests).
  Future<void> idle() {
    if (_isIdle()) return Future.value();
    return (_idle ??= Completer<void>()).future;
  }

  void dispose() {
    _disposed = true;
    _updates.close();
  }

  // ── intern ───────────────────────────────────────────────────────────────

  void _pump() {
    if (!_started || _disposed) return;
    while (_running.length < concurrency) {
      final next = _nextRunnable();
      if (next == null) break;
      _running.add(next.id);
      unawaited(_run(next));
    }
    _checkIdle();
  }

  _JobRow? _nextRunnable() {
    if (_handlers.isEmpty) return null;
    final types = _handlers.keys.toList();
    final placeholders = List.filled(types.length, '?').join(', ');
    final excluded = _running.toList();
    final notIn = excluded.isEmpty
        ? ''
        : 'AND id NOT IN (${List.filled(excluded.length, '?').join(', ')})';
    final rows = db.raw.select(
      "SELECT * FROM job WHERE status = 'queued' AND type IN ($placeholders) $notIn "
      'ORDER BY created_at, id LIMIT 1',
      [...types, ...excluded],
    );
    return rows.isEmpty ? null : _JobRow.fromRow(rows.first);
  }

  Future<void> _run(_JobRow job) async {
    _setStatus(job.id, JobStatus.running);
    _emit(JobUpdate(id: job.id, type: job.type, status: JobStatus.running, progress: job.progress));
    _logger.info('jobs', 'Start ${job.type} ${job.id}');

    final context = JobContext._(job.id, job.type, job.payload, this);
    var status = JobStatus.done;
    String? error;
    try {
      await _handlers[job.type]!(context);
    } on JobCancelled {
      status = JobStatus.cancelled;
    } catch (e, stack) {
      status = JobStatus.failed;
      error = _describe(e, job.type);
      _logger.error('jobs', 'Fehler in ${job.type} ${job.id}', e, stack);
    }

    if (_disposed) return;
    final progress = status == JobStatus.done ? 1.0 : (_lastReported[job.id] ?? job.progress);
    db.raw.execute(
      'UPDATE job SET status = ?, progress = ?, error = ?, updated_at = ? WHERE id = ?',
      [status.name, progress, error, _nowMs(), job.id],
    );
    _running.remove(job.id);
    _cancelRequested.remove(job.id);
    _lastReported.remove(job.id);
    _emit(JobUpdate(id: job.id, type: job.type, status: status, progress: progress, error: error));
    _logger.info('jobs', 'Ende ${job.type} ${job.id}: ${status.name}');
    _pump();
  }

  void _reportProgress(JobContext ctx, double value, String? message) {
    final last = _lastReported[ctx.id] ?? -1;
    // Datenbank und UI nur bei spürbarer Änderung aktualisieren.
    if (message == null && (value - last).abs() < 0.005 && value < 1) return;
    _lastReported[ctx.id] = value;
    db.raw.execute(
      'UPDATE job SET progress = ?, updated_at = ? WHERE id = ?',
      [value, _nowMs(), ctx.id],
    );
    _emit(JobUpdate(
      id: ctx.id,
      type: ctx.type,
      status: JobStatus.running,
      progress: value,
      message: message,
    ));
  }

  void _checkpoint(JobContext ctx, Map<String, Object?> state) {
    ctx.payload[_checkpointKey] = state;
    db.raw.execute(
      'UPDATE job SET payload_json = ?, updated_at = ? WHERE id = ?',
      [jsonEncode(ctx.payload), _nowMs(), ctx.id],
    );
  }

  void _setStatus(String id, JobStatus status) {
    db.raw.execute(
      'UPDATE job SET status = ?, updated_at = ? WHERE id = ?',
      [status.name, _nowMs(), id],
    );
  }

  _JobRow? _row(String id) {
    final rows = db.raw.select('SELECT * FROM job WHERE id = ?', [id]);
    return rows.isEmpty ? null : _JobRow.fromRow(rows.first);
  }

  bool _isIdle() => _running.isEmpty && (!_started || _nextRunnable() == null);

  void _checkIdle() {
    final waiter = _idle;
    if (waiter != null && _isIdle()) {
      _idle = null;
      waiter.complete();
    }
  }

  void _emit(JobUpdate update) {
    if (!_updates.isClosed) _updates.add(update);
  }

  static int _nowMs() => DateTime.now().millisecondsSinceEpoch;
}

class _JobRow {
  _JobRow(this.id, this.type, this.payload, this.status, this.progress, this.error);

  factory _JobRow.fromRow(Map<String, Object?> row) => _JobRow(
        row['id']! as String,
        row['type']! as String,
        (jsonDecode(row['payload_json']! as String) as Map).cast<String, Object?>(),
        JobStatus.values.byName(row['status']! as String),
        (row['progress']! as num).toDouble(),
        row['error'] as String?,
      );

  final String id;
  final String type;
  final Map<String, Object?> payload;
  final JobStatus status;
  final double progress;
  final String? error;
}
