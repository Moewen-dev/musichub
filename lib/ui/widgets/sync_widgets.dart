import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/library/library_query.dart';
import '../../core/sync/favorites_sync.dart';
import '../../core/sync/playlist_sync.dart';
import '../../core/sync/sync_diff.dart';
import '../../core/sync/sync_store.dart';
import '../../l10n/l10n.dart';

String serviceName(String service) => switch (service) {
      'tidal' => 'Tidal',
      'spotify' => 'Spotify',
      _ => service,
    };

/// Datum und Uhrzeit im Format der Oberflächensprache.
String formatWhen(BuildContext context, DateTime t) {
  final m = MaterialLocalizations.of(context);
  final time = m.formatTimeOfDay(TimeOfDay.fromDateTime(t), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
  return '${m.formatCompactDate(t)} $time';
}

/// Sync-Ziele einer Playlist mit „Synchronisieren“ (LH-30/31).
class SyncPanel extends StatefulWidget {
  const SyncPanel({super.key, required this.services, required this.playlist});

  final AppServices services;
  final PlaylistRow playlist;

  @override
  State<SyncPanel> createState() => _SyncPanelState();
}

class _SyncPanelState extends State<SyncPanel> {
  late final SyncStore _store = SyncStore(widget.services.database);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final targets = _store.targets(playlistId: widget.playlist.id);
    final free = AppServices.syncServices
        .where((s) => !targets.any((t) => t.service == s) && s != widget.playlist.originService)
        .toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.sync, size: 18, color: theme.colorScheme.onSurfaceVariant),
          if (targets.isEmpty) Text(context.l10n.notTransferredAnywhere, style: muted),
          for (final t in targets) _target(context, t, muted),
          if (free.isNotEmpty)
            TextButton.icon(
              onPressed: () => _addTarget(free),
              icon: const Icon(Icons.add, size: 18),
              label: Text(context.l10n.transferToServiceEllipsis),
            ),
        ],
      ),
    );
  }

  Widget _target(BuildContext context, SyncTarget t, TextStyle? muted) {
    final when = t.lastSyncedAt == null ? context.l10n.neverTransferredLower : context.l10n.lastSyncedLower(formatWhen(context, t.lastSyncedAt!));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.tonalIcon(
          onPressed: () async {
            await showSyncDialog(context, widget.services, t);
            if (mounted) setState(() {});
          },
          icon: const Icon(Icons.cloud_upload_outlined, size: 18),
          label: Text(context.l10n.syncTo(serviceName(t.service))),
        ),
        const SizedBox(width: 6),
        Text([if (t.mode == SyncMode.append) context.l10n.appendOnly, when].join(' · '), style: muted),
        PopupMenuButton<String>(
          tooltip: context.l10n.syncTarget,
          icon: const Icon(Icons.more_vert, size: 18),
          onSelected: (v) => _targetAction(t, v),
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
              value: 'append',
              checked: t.mode == SyncMode.append,
              child: Text(context.l10n.appendOnlyLong),
            ),
            PopupMenuItem(value: 'log', child: Text(context.l10n.syncLog)),
            PopupMenuItem(value: 'remove', child: Text(context.l10n.removeSyncTarget)),
          ],
        ),
      ],
    );
  }

  Future<void> _targetAction(SyncTarget t, String action) async {
    switch (action) {
      case 'append':
        _store.setMode(t.id, t.mode == SyncMode.append ? SyncMode.mirror : SyncMode.append);
      case 'log':
        await showSyncLog(context, widget.services, target: t);
      case 'remove':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.l10n.removeSyncTargetTitle),
            content: Text(
              context.l10n.removeSyncTargetText(serviceName(t.service)),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.cancel)),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.remove)),
            ],
          ),
        );
        if (ok == true) _store.removeTarget(t.id);
    }
    if (mounted) setState(() {});
  }

  Future<void> _addTarget(List<String> services) async {
    final choice = await showDialog<(String, String?)>(
      context: context,
      builder: (context) => _AddTargetDialog(services: widget.services, available: services),
    );
    if (choice == null || !mounted) return;
    try {
      final id = _store.addTarget(widget.playlist.id, choice.$1, remotePlaylistId: choice.$2);
      setState(() {});
      await showSyncDialog(context, widget.services, _store.target(id)!);
      if (mounted) setState(() {});
    } on StateError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

/// Dienst wählen und „neu anlegen“ oder mit vorhandener Playlist verknüpfen.
class _AddTargetDialog extends StatefulWidget {
  const _AddTargetDialog({required this.services, required this.available});

  final AppServices services;
  final List<String> available;

  @override
  State<_AddTargetDialog> createState() => _AddTargetDialogState();
}

class _AddTargetDialogState extends State<_AddTargetDialog> {
  late String _service = widget.available.first;
  String? _link; // origin_id der importierten Playlist

  @override
  Widget build(BuildContext context) {
    final connected = widget.services.connectionFor(_service).isConnected;
    final imported = LibraryQuery(widget.services.database)
        .playlists()
        .where((p) => p.originService == _service && p.readable)
        .toList();
    final originIds = {
      for (final r in widget.services.database.raw.select(
        'SELECT id, origin_id FROM playlist WHERE origin_service = ? AND deleted_at IS NULL',
        [_service],
      ))
        r['id'] as String: r['origin_id'] as String,
    };
    return AlertDialog(
      title: Text(context.l10n.transferToService),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.available.length > 1)
              SegmentedButton<String>(
                segments: [for (final s in widget.available) ButtonSegment(value: s, label: Text(serviceName(s)))],
                selected: {_service},
                onSelectionChanged: (v) => setState(() {
                  _service = v.single;
                  _link = null;
                }),
              ),
            if (!connected)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(context.l10n.serviceNotConnected(serviceName(_service)),
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 8),
            RadioGroup<String?>(
              groupValue: _link,
              onChanged: (v) => setState(() => _link = v),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    RadioListTile<String?>(
                      value: null,
                      title: Text(context.l10n.createPlaylistIn(serviceName(_service))),
                      subtitle: const Text('empfohlen'),
                    ),
                    for (final p in imported)
                      RadioListTile<String?>(
                        value: originIds[p.id],
                        title: Text(context.l10n.linkWith(p.name)),
                        subtitle: Text(context.l10n.overwrittenOnFirstSync(p.itemCount)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: connected ? () => Navigator.pop(context, (_service, _link)) : null,
          child: Text(context.l10n.continueToPreview),
        ),
      ],
    );
  }
}

/// Vorschau (LH-32) mit Entscheidungen zu externen Änderungen (LH-36),
/// danach Ausführung. Gibt `true` zurück, wenn synchronisiert wurde.
Future<bool> showSyncDialog(BuildContext context, AppServices services, SyncTarget target) async {
  final done = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SyncDialog(services: services, target: target),
  );
  if (done == true) services.changes.notify();
  return done == true;
}

class _SyncDialog extends StatefulWidget {
  const _SyncDialog({required this.services, required this.target});

  final AppServices services;
  final SyncTarget target;

  @override
  State<_SyncDialog> createState() => _SyncDialogState();
}

class _SyncDialogState extends State<_SyncDialog> {
  late final PlaylistSync _sync = widget.services.playlistSync(widget.target.service);
  final _adopt = <String, bool>{};
  SyncPreview? _preview;
  Object? _error;
  String? _progress;
  bool _confirmed = false;
  SyncResult? _result;

  String get _name => serviceName(widget.target.service);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      // Läuft auch aus initState, da ist context.l10n noch nicht erlaubt.
      _progress = L10n.current.loadingStateIn(_name);
    });
    try {
      final p = await _sync.preview(_sync.store.target(widget.target.id)!, adopt: _adopt);
      if (mounted) setState(() => _preview = p);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _run() async {
    setState(() {
      _error = null;
      _progress = context.l10n.starting;
    });
    try {
      final r = await _sync.run(
        _sync.store.target(widget.target.id)!,
        adopt: _adopt,
        progress: (m) {
          if (mounted) setState(() => _progress = m);
        },
      );
      if (mounted) setState(() => _result = r);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    final busy = _progress != null;
    return AlertDialog(
      title: Text(p == null ? context.l10n.syncToTitle(_name) : context.l10n.playlistToService(p.playlistName, _name)),
      content: SizedBox(
        width: 560,
        child: _result != null
            ? _resultView(_result!)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (busy) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    Text(_progress!),
                  ],
                  if (_error != null)
                    Text(context.l10n.errorWith('$_error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  if (p != null && !busy) Flexible(child: _previewView(context, p)),
                ],
              ),
      ),
      actions: _result != null
          ? [FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.done))]
          : [
              TextButton(onPressed: busy ? null : () => Navigator.pop(context, false), child: Text(context.l10n.cancel)),
              if (_error != null) TextButton(onPressed: busy ? null : _load, child: Text(context.l10n.reload)),
              FilledButton(
                onPressed: busy || p == null || !p.hasChanges || (p.firstLink && !_confirmed) ? null : _run,
                child: Text(context.l10n.synchronize),
              ),
            ],
    );
  }

  Widget _resultView(SyncResult r) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.adopted > 0 ? context.l10n.syncResultAdopted(r.added, r.removed, r.moved, r.adopted, _name) : context.l10n.syncResult(r.added, r.removed, r.moved)),
          if (!r.verified)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(context.l10n.syncNotVerified),
            ),
        ],
      );

  Widget _previewView(BuildContext context, SyncPreview p) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final skipped = LibraryQuery(widget.services.database).tracks(ids: {...p.unresolved, ...p.unavailable});
    Widget section(IconData icon, Color? color, String title, List<Widget> children) => ExpansionTile(
          leading: Icon(icon, color: color),
          title: Text(title),
          dense: true,
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(left: 40, bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
    List<Widget> lines(List<String> ids) => [
          for (final id in ids.take(200)) Text(p.label(id), style: muted),
          if (ids.length > 200) Text(context.l10n.andMore(ids.length - 200), style: muted),
        ];

    return ListView(
      shrinkWrap: true,
      children: [
        if (p.createRemote) Text(context.l10n.playlistWillBeCreated(_name)),
        if (!p.hasChanges) Text(context.l10n.allInSync),
        if (p.diff.added.isNotEmpty)
          section(Icons.add_circle_outline, Colors.green, context.l10n.diffAdd(p.diff.added.length), lines(p.diff.added)),
        if (p.diff.removed.isNotEmpty)
          section(Icons.remove_circle_outline, theme.colorScheme.error, context.l10n.diffRemove(p.diff.removed.length),
              lines(p.diff.removed)),
        if (p.diff.moved > 0)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.swap_vert),
            title: Text(context.l10n.diffMove(p.diff.moved)),
          ),
        if (p.diff.external.isNotEmpty)
          section(Icons.edit_note, theme.colorScheme.tertiary,
              context.l10n.diffExternal(p.diff.external.length, _name), [
            if (!p.hubEditable)
              Text(context.l10n.importedChangesOverwritten(_name), style: muted),
            for (final e in p.diff.external)
              Row(
                children: [
                  Expanded(
                    child: Text('${e.added ? context.l10n.addedLower : context.l10n.removedLower}: ${p.label(e.trackId)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (p.hubEditable)
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: true, label: Text(context.l10n.accept)),
                        ButtonSegment(value: false, label: Text(context.l10n.discard)),
                      ],
                      selected: {_adopt[e.trackId] ?? true},
                      onSelectionChanged: (v) {
                        _adopt[e.trackId] = v.single;
                        _load();
                      },
                    ),
                ],
              ),
          ]),
        if (skipped.isNotEmpty)
          section(Icons.warning_amber, Colors.orange, context.l10n.notAvailableIn(skipped.length, _name), [
            Text(context.l10n.notAvailableHint, style: muted),
            for (final r in skipped.take(200)) Text('${r.title} – ${r.artists}', style: muted),
          ]),
        if (p.firstLink)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _confirmed,
            onChanged: (v) => setState(() => _confirmed = v ?? false),
            title: Text(context.l10n.allowAdoptExisting(_name)),
          ),
        const SizedBox(height: 4),
        Text(context.l10n.backupBeforeSync, style: muted),
      ],
    );
  }
}

/// Protokoll vergangener Sync-Vorgänge (LH-38).
Future<void> showSyncLog(BuildContext context, AppServices services, {SyncTarget? target}) {
  final runs = SyncStore(services.database).runs(targetId: target?.id);
  return showDialog<void>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
      return AlertDialog(
        title: Text(context.l10n.syncLogTitle),
        content: SizedBox(
          width: 560,
          child: runs.isEmpty
              ? Text(context.l10n.noSyncRuns)
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in runs)
                      ExpansionTile(
                        dense: true,
                        tilePadding: EdgeInsets.zero,
                        leading: Icon(
                          switch (r.status) {
                            'ok' => Icons.check_circle_outline,
                            'failed' => Icons.error_outline,
                            _ => Icons.hourglass_empty,
                          },
                          color: r.status == 'failed' ? theme.colorScheme.error : null,
                        ),
                        title: Text('${formatWhen(context, r.startedAt)} · +${r.added} −${r.removed}'),
                        subtitle: r.log == null || r.log!.isEmpty ? null : Text(r.log!, maxLines: 2),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        childrenPadding: const EdgeInsets.only(left: 40, bottom: 8),
                        children: [
                          if (r.unavailable.isEmpty) Text(context.l10n.allSongsTransferred, style: muted),
                          if (r.unavailable.isNotEmpty) Text(context.l10n.notTransferred, style: muted),
                          for (final u in r.unavailable) Text(u, style: muted),
                        ],
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.close))],
      );
    },
  );
}

/// Lieblingssongs aus anderen Diensten übertragen (LH-35).
Future<void> showFavoritesSyncDialog(BuildContext context, AppServices services, String service) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FavoritesDialog(services: services, service: service),
    );

class _FavoritesDialog extends StatefulWidget {
  const _FavoritesDialog({required this.services, required this.service});

  final AppServices services;
  final String service;

  @override
  State<_FavoritesDialog> createState() => _FavoritesDialogState();
}

class _FavoritesDialogState extends State<_FavoritesDialog> {
  late final FavoritesSync _sync = widget.services.favoritesSync(widget.service);
  FavoritesPreview? _preview;
  Object? _error;
  bool _busy = true;
  int? _done;

  String get _name => serviceName(widget.service);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _sync.preview();
      if (mounted) setState(() => _preview = p);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      final n = await _sync.run(_preview!);
      widget.services.changes.notify();
      if (mounted) setState(() => _done = n);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    final muted = Theme.of(context).textTheme.bodySmall;
    return AlertDialog(
      title: Text(context.l10n.favoritesTo(_name)),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(context.l10n.errorWith('$_error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_done != null) Text(context.l10n.favoritesSaved(_done!, _name)),
            if (p != null && _done == null) ...[
              Text(p.toAdd.isEmpty
                  ? context.l10n.favoritesAllSaved(_name)
                  : context.l10n.favoritesToAdd(p.toAdd.length, _name)),
              if (p.unresolved.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(context.l10n.favoritesUnresolved(p.unresolved.length, _name), style: muted),
                ),
            ],
          ],
        ),
      ),
      actions: [
        if (_done == null)
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        if (_done == null)
          FilledButton(
            onPressed: _busy || p == null || p.toAdd.isEmpty ? null : _run,
            child: Text(context.l10n.transfer),
          ),
        if (_done != null) FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.done)),
      ],
    );
  }
}
