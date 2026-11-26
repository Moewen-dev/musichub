import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/service_connection.dart';
import '../../core/db/undo.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/matching/match_engine.dart';
import '../../core/matching/match_scorer.dart';
import '../../core/matching/match_store.dart';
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
    required this.label,
    required this.stats,
    required this.connection,
    required this.onStart,
    required this.onLocal,
    required this.onRetry,
  });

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
    return SizedBox(
      width: 360,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListenableBuilder(
            listenable: connection,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nach $label', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (s != null)
                  Text(
                    'Direkt aus $label: ${s.direct}\n'
                    'Zugeordnet: ${s.auto + s.confirmed} (davon bestätigt: ${s.confirmed})\n'
                    'Zu prüfen: ${s.review} · nicht vorhanden: ${s.missing}\n'
                    'Noch offen: ${s.pending}',
                    style: theme.textTheme.bodyMedium,
                  ),
                const SizedBox(height: 12),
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
