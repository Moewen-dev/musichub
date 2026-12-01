import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_query.dart';
import '../../core/sync/sync_diff.dart';
import '../../core/sync/sync_store.dart';
import '../theme.dart';
import '../widgets/sync_widgets.dart';
import '../widgets/track_list.dart';
import '../../l10n/l10n.dart';

/// Überblick: welche Playlists in welche Dienste übertragen werden,
/// plus Lieblingssongs und Protokoll an einer Stelle.
class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key, required this.services, required this.onOpenPlaylists});

  final AppServices services;
  final VoidCallback onOpenPlaylists;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  late final SyncStore _store = SyncStore(widget.services.database);
  late final LibraryQuery _query = LibraryQuery(widget.services.database);
  StreamSubscription<JobUpdate>? _jobs;

  List<SyncTarget> _targets = const [];
  Map<String, PlaylistRow> _playlists = const {};
  Map<String, SyncRun?> _lastRun = const {};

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
      _playlists = {for (final p in _query.playlists()) p.id: p};
      _targets = [
        for (final t in _store.targets())
          if (_playlists.containsKey(t.playlistId)) t,
      ]..sort((a, b) => _playlists[a.playlistId]!.name.toLowerCase().compareTo(_playlists[b.playlistId]!.name.toLowerCase()));
      _lastRun = {for (final t in _targets) t.id: _store.runs(targetId: t.id, limit: 1).firstOrNull};
    });
  }

  Future<void> _sync(SyncTarget t) async {
    await showSyncDialog(context, widget.services, t);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      children: [
        Row(
          children: [
            Expanded(child: isWideLayout(context) ? Text(context.l10n.navSync, style: theme.textTheme.headlineSmall) : const SizedBox()),
            TextButton.icon(
              onPressed: () => showSyncLog(context, widget.services),
              icon: const Icon(Icons.history, size: 18),
              label: Text(context.l10n.syncLog),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(context.l10n.syncIntro, style: muted),
        const SizedBox(height: 24),
        Text(context.l10n.navPlaylists, style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        if (_targets.isEmpty)
          _EmptyTargets(onOpenPlaylists: widget.onOpenPlaylists)
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, t) in _targets.indexed) ...[
                  if (i > 0) const Divider(),
                  _TargetRow(
                    target: t,
                    playlist: _playlists[t.playlistId]!,
                    lastRun: _lastRun[t.id],
                    onSync: () => _sync(t),
                    onLog: () => showSyncLog(context, widget.services, target: t),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 32),
        Text(context.l10n.favoriteSongs, style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final s in AppServices.syncServices)
              OutlinedButton.icon(
                onPressed: () async {
                  await showFavoritesSyncDialog(context, widget.services, s);
                  _reload();
                },
                icon: Icon(Icons.favorite_border, color: Hub.service(s)),
                label: Text(context.l10n.transferFavorites(serviceName(s))),
              ),
          ],
        ),
      ],
    );
  }
}

class _TargetRow extends StatelessWidget {
  const _TargetRow({
    required this.target,
    required this.playlist,
    required this.lastRun,
    required this.onSync,
    required this.onLog,
  });

  final SyncTarget target;
  final PlaylistRow playlist;
  final SyncRun? lastRun;
  final VoidCallback onSync;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall;
    final failed = lastRun?.status == 'failed';
    final when = target.lastSyncedAt;
    final status = failed
        ? context.l10n.lastAttemptFailed
        : when == null
            ? context.l10n.neverTransferred
            : context.l10n.lastSynced(formatWhen(context, when));
    final statusLine = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (failed) ...[
          Icon(Icons.error_outline, size: 16, color: theme.colorScheme.error),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            status,
            style: muted?.copyWith(color: failed ? theme.colorScheme.error : null),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final details = [context.l10n.songCount(playlist.itemCount), if (target.mode == SyncMode.append) context.l10n.appendOnly].join(', ');
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 640;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(playlist.name, style: theme.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(details, style: muted),
                  if (compact) ...[const SizedBox(height: 2), statusLine],
                ],
              ),
            ),
            const SizedBox(width: 16),
            ServiceBadge(target.service),
            const SizedBox(width: 8),
            if (compact)
              IconButton.filledTonal(
                tooltip: context.l10n.syncTo(serviceName(target.service)),
                icon: const Icon(Icons.sync),
                onPressed: onSync,
              )
            else ...[
              SizedBox(width: 200, child: statusLine),
              FilledButton.tonalIcon(
                onPressed: onSync,
                icon: const Icon(Icons.sync, size: 18),
                label: Text(context.l10n.synchronize),
              ),
            ],
            IconButton(tooltip: context.l10n.syncLog, icon: const Icon(Icons.history), onPressed: onLog),
          ],
        ),
      );
    });
  }
}

class _EmptyTargets extends StatelessWidget {
  const _EmptyTargets({required this.onOpenPlaylists});

  final VoidCallback onOpenPlaylists;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.noSyncTargetsTitle, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    context.l10n.noSyncTargetsHint,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            FilledButton(onPressed: onOpenPlaylists, child: Text(context.l10n.toPlaylists)),
          ],
        ),
      ),
    );
  }
}
