import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/service_connection.dart';
import '../../core/db/undo.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/matching/match_engine.dart';
import '../../core/matching/match_scorer.dart';
import '../../core/matching/match_store.dart';
import '../theme.dart';
import '../widgets/track_actions.dart';
import '../widgets/track_list.dart';
import 'duplicates_view.dart';

/// Prüfliste: Abgleich starten und unsichere Zuordnungen entscheiden.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final MatchStore _store = MatchStore(widget.services.database);
  StreamSubscription<JobUpdate>? _jobs;
  List<ReviewItem> _items = const [];
  Map<String, MatchStats> _stats = const {};

  static const _services = ['tidal', 'spotify'];

  @override
  void initState() {
    super.initState();
    _reload();
    _jobs = widget.services.jobs.updates.where((u) => u.status == JobStatus.done).listen((_) => _reload());
    widget.services.changes.addListener(_reload);
  }

  @override
  void dispose() {
    _jobs?.cancel();
    widget.services.changes.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _items = _store.reviewItems();
      _stats = {for (final s in _services) s: _store.stats(s)};
    });
  }

  void _start(String service, {bool localOnly = false, bool retry = false}) {
    widget.services.jobs.enqueue(
      MatchJob.jobType,
      MatchJob.payload(service, localOnly: localOnly, retryNotFound: retry),
    );
  }

  void _confirm(ReviewItem item, ReviewCandidate c) {
    UndoLog(widget.services.database)
        .record('Zuordnung übernommen', () => _store.confirm(item.trackId, item.service, c.serviceTrackId));
    widget.services.changes.notify();
    showUndoSnackBar(context, widget.services, 'Zuordnung übernommen');
  }

  void _missing(ReviewItem item) {
    UndoLog(widget.services.database)
        .record('Als „gibt es nicht“ markiert', () => _store.markMissing(item.trackId, item.service));
    widget.services.changes.notify();
    showUndoSnackBar(context, widget.services, 'Als „gibt es dort nicht“ markiert');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Abgleich', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final s in _services)
              _ServiceCard(
                service: s,
                label: serviceLabel(s),
                stats: _stats[s],
                connection: widget.services.connectionFor(s),
                onStart: () => _start(s),
                onLocal: () => _start(s, localOnly: true),
                onRetry: () => _start(s, retry: true),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          _items.isEmpty ? 'Nichts zu prüfen' : 'Zu prüfen (${_items.length})',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (_items.isEmpty)
          Text(
            'Unsichere Zuordnungen erscheinen hier, nachdem ein Abgleich gelaufen ist.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        for (final item in _items)
          _ReviewCard(
            key: ValueKey('${item.trackId}|${item.service}'),
            item: item,
            onConfirm: (c) => _confirm(item, c),
            onMissing: () => _missing(item),
            onListen: (c) => widget.services.openUrl(AppServices.trackUrl(item.service, c.serviceTrackId)),
          ),
        const SizedBox(height: 24),
        Text('Doppelte Songs', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        DuplicatesView(services: widget.services),
      ],
    );
  }
}

String serviceLabel(String service) => switch (service) {
      'spotify' => 'Spotify',
      'tidal' => 'Tidal',
      _ => service,
    };

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.label,
    required this.stats,
    required this.connection,
    required this.onStart,
    required this.onLocal,
    required this.onRetry,
  });

  final String service;
  final String label;
  final MatchStats? stats;
  final ServiceConnection connection;
  final VoidCallback onStart;
  final VoidCallback onLocal;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = stats;
    final available = s == null ? 0 : s.direct + s.auto + s.confirmed;
    final total = s == null ? 0 : available + s.review + s.missing + s.pending;
    return SizedBox(
      width: 400,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ListenableBuilder(
            listenable: connection,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nach $label', style: theme.textTheme.titleMedium),
                if (total > 0)
                  Text(
                    '$available von $total Songs dort verfügbar',
                    style: theme.textTheme.bodySmall?.copyWith(fontFeatures: Hub.tabular),
                  ),
                const SizedBox(height: 12),
                if (s != null && total > 0) ...[
                  _CoverageMeter(stats: s, color: Hub.service(service)),
                  const SizedBox(height: 12),
                  _Legend(stats: s, label: label, color: Hub.service(service)),
                ] else
                  Text('Noch keine Songs in der Bibliothek.', style: theme.textTheme.bodySmall),
                if (s != null && total > 0 && s.pending == 0) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_outline, size: 16, color: Hub.amber),
                      const SizedBox(width: 6),
                      Flexible(child: Text('Alle Songs sind abgeglichen.', style: theme.textTheme.bodySmall)),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: connection.isConnected && (s?.pending ?? 0) > 0 ? onStart : null,
                      icon: const Icon(Icons.compare_arrows),
                      label: Text('Mit $label abgleichen'),
                    ),
                    OutlinedButton(
                      onPressed: (s?.pending ?? 0) > 0 ? onLocal : null,
                      child: const Text('Nur lokal'),
                    ),
                    if ((s?.missing ?? 0) > 0)
                      TextButton(
                        onPressed: connection.isConnected ? onRetry : null,
                        child: const Text('Nicht Gefundenes erneut suchen'),
                      ),
                  ],
                ),
                if (!connection.isConnected)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Für die Suche in $label erst in den Einstellungen verbinden. '
                      '„Nur lokal“ vergleicht mit bereits importierten $label-Songs.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ein Balken, der zeigt, wie viel der Bibliothek im Dienst schon gefunden
/// ist: direkt aus dem Dienst, zugeordnet, zu prüfen, fehlt, offen.
class _CoverageMeter extends StatelessWidget {
  const _CoverageMeter({required this.stats, required this.color});

  final MatchStats stats;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final parts = [
      (s.direct, color),
      (s.auto + s.confirmed, Hub.amber),
      (s.review, Hub.rose),
      (s.missing, Hub.outlineMuted),
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        height: 10,
        child: ColoredBox(
          color: Hub.ink3,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (n, c) in parts)
                if (n > 0) Expanded(flex: n, child: ColoredBox(color: c)),
              if (s.pending > 0) Expanded(flex: s.pending, child: const SizedBox()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.stats, required this.label, required this.color});

  final MatchStats stats;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: Hub.tabular);
    Widget entry(Color c, String text, int n) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text('$text $n', style: style),
          ],
        );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        entry(color, 'Aus $label', s.direct),
        entry(Hub.amber, s.confirmed > 0 ? 'Zugeordnet (${s.confirmed} bestätigt)' : 'Zugeordnet', s.auto + s.confirmed),
        if (s.review > 0) entry(Hub.rose, 'Zu prüfen', s.review),
        if (s.missing > 0) entry(Hub.outlineMuted, 'Gibt es dort nicht', s.missing),
        if (s.pending > 0) entry(Hub.ink4, 'Noch offen', s.pending),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    super.key,
    required this.item,
    required this.onConfirm,
    required this.onMissing,
    required this.onListen,
  });

  final ReviewItem item;
  final void Function(ReviewCandidate) onConfirm;
  final VoidCallback onMissing;
  final void Function(ReviewCandidate) onListen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final src = item.source;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('In deiner Bibliothek → gesucht in ${serviceLabel(item.service)}', style: muted),
            const SizedBox(height: 4),
            Text(src.displayTitle, style: theme.textTheme.titleMedium),
            Text(
              [src.artists.join(', '), ?src.album, formatDuration(src.durationMs)].where((s) => s.isNotEmpty).join(' · '),
              style: theme.textTheme.bodyMedium,
            ),
            const Divider(height: 20),
            for (final c in item.candidates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _Confidence(c.confidence),
                title: Text(c.input.displayTitle),
                subtitle: Text(
                  [c.input.artists.join(', '), ?c.input.album, formatDuration(c.input.durationMs)]
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: 'In ${serviceLabel(item.service)} anhören',
                      icon: const Icon(Icons.open_in_new),
                      onPressed: () => onListen(c),
                    ),
                    FilledButton.tonal(onPressed: () => onConfirm(c), child: const Text('Übernehmen')),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onMissing, child: const Text('Gibt es dort nicht')),
            ),
          ],
        ),
      ),
    );
  }
}

class _Confidence extends StatelessWidget {
  const _Confidence(this.value);

  final double value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = value >= MatchScorer.autoThreshold - 0.05 ? scheme.primary : scheme.tertiary;
    return SizedBox(
      width: 48,
      child: Text(
        '${(value * 100).round()} %',
        textAlign: TextAlign.center,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}
