import '../jobs/job_queue.dart';
import '../log/app_logger.dart';
import '../model/remote.dart';
import '../net/api_client.dart';
import 'match_scorer.dart';
import 'match_store.dart';
import '../../l10n/l10n.dart';

/// Suche in einem Zieldienst (Adapter je Dienst).
abstract interface class MatchTarget {
  String get service;

  /// Tracks mit genau dieser ISRC.
  Future<List<RemoteTrack>> byIsrc(String isrc);

  /// Freie Suche nach Titel und Künstler (max. ~10 Treffer).
  Future<List<RemoteTrack>> search(MatchInput query);
}

/// Ordnet eigene Tracks einem Zieldienst zu (Pflichtenheft Kap. 5):
///
/// 1. Eigener Dienst-Track vorhanden → nichts zu tun (gar nicht „pending“).
/// 2. Lokale Kandidaten (schon importierte Tracks des Zieldienstes).
/// 3. ISRC-Suche im Dienst.
/// 4. Freie Suche im Dienst, Fuzzy-Score.
///
/// Ohne [target] wird nur lokal abgeglichen; dann wird „nicht gefunden“
/// nicht gespeichert, weil im Dienst nicht gesucht wurde.
class MatchEngine {
  MatchEngine(this.store, this.service, {this.target, AppLogger? logger})
      : _logger = logger ?? AppLogger.silent;

  final MatchStore store;
  final String service;
  final MatchTarget? target;
  final AppLogger _logger;
  LocalCandidateIndex? _index;

  LocalCandidateIndex get index => _index ??= store.localCandidates(service);

  /// Gibt die Entscheidung zurück, `null` wenn nichts gespeichert wurde.
  Future<MatchDecision?> matchTrack(String trackId) async {
    final source = store.trackInput(trackId);
    if (source == null) return null;

    final candidates = <String, ScoredCandidate>{
      for (final c in index.find(source, excludeTrackId: trackId)) c.serviceTrackId: c,
    };
    if (_decide(candidates) == MatchDecision.auto || target == null) {
      final decision = _decide(candidates);
      if (decision == MatchDecision.none) return null;
      return _save(trackId, candidates, decision);
    }

    if (source.isrc != null) {
      _addRemote(candidates, source, await target!.byIsrc(source.isrc!));
      if (_decide(candidates) == MatchDecision.auto) return _save(trackId, candidates, MatchDecision.auto);
    }
    _addRemote(candidates, source, await target!.search(source));
    return _save(trackId, candidates, _decide(candidates));
  }

  void _addRemote(Map<String, ScoredCandidate> into, MatchInput source, List<RemoteTrack> found) {
    for (final t in found) {
      final input = MatchInput.fromRemote(t);
      var score = MatchScorer.score(source, input);
      // Nicht abspielbare Tracks nur nehmen, wenn es nichts anderes gibt.
      if (!t.available) {
        score = MatchScore(
          total: score.total * 0.9,
          title: score.title,
          artist: score.artist,
          duration: score.duration,
          album: score.album,
          penalty: score.penalty,
          isrcMatch: score.isrcMatch,
        );
      }
      final existing = into[t.id];
      if (existing == null || existing.score.total < score.total) {
        into[t.id] = ScoredCandidate(t.id, input, score, remote: t);
      }
    }
  }

  MatchDecision _decide(Map<String, ScoredCandidate> candidates) {
    if (candidates.isEmpty) return MatchDecision.none;
    var best = 0.0;
    for (final c in candidates.values) {
      if (c.score.total > best) best = c.score.total;
    }
    return MatchScorer.decide(best);
  }

  MatchDecision _save(String trackId, Map<String, ScoredCandidate> candidates, MatchDecision decision) {
    final ranked = candidates.values.toList();
    rankCandidates(ranked);
    store.saveResult(trackId, service, ranked, decision);
    if (ranked.isNotEmpty) {
      _logger.debug('match', '$service $trackId → ${decision.name} ${ranked.first.score}');
    }
    return decision;
  }
}

/// Hintergrund-Job „Abgleich mit Dienst X“.
///
/// Payload: `service` (Pflicht), `localOnly` (nur eigene Datenbank),
/// `retryNotFound` (früher nicht Gefundenes erneut suchen).
class MatchJob {
  MatchJob({required this.store, required this.targetFor, AppLogger? logger})
      : _logger = logger ?? AppLogger.silent;

  static const jobType = 'match.run';
  static const _batch = 200;

  final MatchStore store;
  final MatchTarget Function(String service) targetFor;
  final AppLogger _logger;

  static Map<String, Object?> payload(String service, {bool localOnly = false, bool retryNotFound = false}) =>
      {'service': service, 'localOnly': localOnly, 'retryNotFound': retryNotFound};

  Future<void> run(JobContext ctx) async {
    final service = ctx.payload['service']! as String;
    final localOnly = ctx.payload['localOnly'] == true;
    final retry = ctx.payload['retryNotFound'] == true;
    final label = service[0].toUpperCase() + service.substring(1);

    final state = ctx.resumeState ?? {};
    var after = (state['after'] as String?) ?? '';
    var done = (state['done'] as int?) ?? 0;
    final counts = {
      for (final d in MatchDecision.values) d.name: ((state['counts'] as Map?)?[d.name] as int?) ?? 0,
    };
    final total = done + store.pendingCount(service, retryNotFound: retry);

    final engine = MatchEngine(store, service, target: localOnly ? null : targetFor(service), logger: _logger);
    ctx.progress(0, L10n.current.progressMatchPrepare(label));
    _logger.info('match', 'Abgleich $service gestartet: ${total - done} offen, ${engine.index.length} lokale Kandidaten');

    while (true) {
      final ids = store.pendingTrackIds(service, after: after, limit: _batch, retryNotFound: retry);
      if (ids.isEmpty) break;
      for (final id in ids) {
        ctx.throwIfCancelled();
        try {
          final decision = await engine.matchTrack(id);
          if (decision != null) counts[decision.name] = counts[decision.name]! + 1;
        } on ApiException catch (e) {
          // Anmeldung/Rechte → abbrechen; sonst (z. B. ungültige Suchanfrage)
          // nur diesen Song überspringen.
          if (e.statusCode == 401 || e.statusCode == 403) rethrow;
          _logger.warning('match', 'Song $id übersprungen: $e');
        }
        after = id;
        done++;
        ctx.progress(total == 0 ? 1 : done / total, L10n.current.progressMatch(label, done, total));
      }
      ctx.checkpoint({'after': after, 'done': done, 'counts': counts});
    }
    _logger.info('match', 'Abgleich $service fertig: $counts');
  }
}
