import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/library/library_query.dart';
import '../../core/sync/favorites_sync.dart';
import '../../core/sync/playlist_sync.dart';
import '../../core/sync/sync_diff.dart';
import '../../core/sync/sync_store.dart';

String serviceName(String service) => switch (service) {
      'tidal' => 'Tidal',
      'spotify' => 'Spotify',
      _ => service,
    };

String formatWhen(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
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
          if (targets.isEmpty) Text('Wird in keinen Dienst übertragen', style: muted),
          for (final t in targets) _target(context, t, muted),
          if (free.isNotEmpty)
            TextButton.icon(
              onPressed: () => _addTarget(free),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('In Dienst übertragen …'),
            ),
        ],
      ),
    );
  }

  Widget _target(BuildContext context, SyncTarget t, TextStyle? muted) {
    final when = t.lastSyncedAt == null ? 'noch nie übertragen' : 'zuletzt ${formatWhen(t.lastSyncedAt!)}';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.tonalIcon(
          onPressed: () async {
            await showSyncDialog(context, widget.services, t);
            if (mounted) setState(() {});
          },
          icon: const Icon(Icons.cloud_upload_outlined, size: 18),
          label: Text('Nach ${serviceName(t.service)} synchronisieren'),
        ),
        const SizedBox(width: 6),
        Text('${t.mode == SyncMode.append ? 'nur hinzufügen · ' : ''}$when', style: muted),
        PopupMenuButton<String>(
          tooltip: 'Sync-Ziel',
          icon: const Icon(Icons.more_vert, size: 18),
          onSelected: (v) => _targetAction(t, v),
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
              value: 'append',
              checked: t.mode == SyncMode.append,
              child: const Text('Nur hinzufügen, nie entfernen'),
            ),
            const PopupMenuItem(value: 'log', child: Text('Protokoll')),
            const PopupMenuItem(value: 'remove', child: Text('Sync-Ziel entfernen')),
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
            title: const Text('Sync-Ziel entfernen?'),
            content: Text(
              'Die Playlist in ${serviceName(t.service)} bleibt bestehen, wird aber nicht mehr aktualisiert.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Entfernen')),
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
      title: const Text('In Dienst übertragen'),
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
                child: Text('${serviceName(_service)} ist nicht verbunden (Einstellungen).',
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
                      title: Text('Neue Playlist in ${serviceName(_service)} anlegen'),
                      subtitle: const Text('empfohlen'),
                    ),
                    for (final p in imported)
                      RadioListTile<String?>(
                        value: originIds[p.id],
                        title: Text('Mit „${p.name}“ verknüpfen'),
                        subtitle: Text('${p.itemCount} Songs · wird beim ersten Sync überschrieben'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(
          onPressed: connected ? () => Navigator.pop(context, (_service, _link)) : null,
          child: const Text('Weiter zur Vorschau'),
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
      _progress = 'Lade Stand in $_name …';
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
      _progress = 'Starte …';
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
      title: Text(p == null ? 'Sync nach $_name' : '„${p.playlistName}“ → $_name'),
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
                    Text('Fehler: $_error', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  if (p != null && !busy) Flexible(child: _previewView(context, p)),
                ],
              ),
      ),
      actions: _result != null
          ? [FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Fertig'))]
          : [
              TextButton(onPressed: busy ? null : () => Navigator.pop(context, false), child: const Text('Abbrechen')),
              if (_error != null) TextButton(onPressed: busy ? null : _load, child: const Text('Neu laden')),
              FilledButton(
                onPressed: busy || p == null || !p.hasChanges || (p.firstLink && !_confirmed) ? null : _run,
                child: const Text('Synchronisieren'),
              ),
            ],
    );
  }

  Widget _resultView(SyncResult r) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Fertig: ${r.added} hinzugefügt, ${r.removed} entfernt, ${r.moved} verschoben'
              '${r.adopted > 0 ? ', ${r.adopted} Änderung(en) aus $_name übernommen' : ''}.'),
          if (!r.verified)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Der Stand im Dienst weicht noch ab. Beim nächsten Sync wird neu verglichen.'),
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
          if (ids.length > 200) Text('… und ${ids.length - 200} weitere', style: muted),
        ];

    return ListView(
      shrinkWrap: true,
      children: [
        if (p.createRemote) Text('Die Playlist wird in $_name neu angelegt.'),
        if (!p.hasChanges) const Text('Alles synchron – nichts zu tun.'),
        if (p.diff.added.isNotEmpty)
          section(Icons.add_circle_outline, Colors.green, '${p.diff.added.length} hinzufügen', lines(p.diff.added)),
        if (p.diff.removed.isNotEmpty)
          section(Icons.remove_circle_outline, theme.colorScheme.error, '${p.diff.removed.length} entfernen',
              lines(p.diff.removed)),
        if (p.diff.moved > 0)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.swap_vert),
            title: Text('${p.diff.moved} umsortieren'),
          ),
        if (p.diff.external.isNotEmpty)
          section(Icons.edit_note, theme.colorScheme.tertiary,
              '${p.diff.external.length} Änderung(en) direkt in $_name', [
            if (!p.hubEditable)
              Text('Importierte Playlist: Änderungen in $_name werden überschrieben.', style: muted),
            for (final e in p.diff.external)
              Row(
                children: [
                  Expanded(
                    child: Text('${e.added ? 'hinzugefügt' : 'entfernt'}: ${p.label(e.trackId)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (p.hubEditable)
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: true, label: Text('Übernehmen')),
                        ButtonSegment(value: false, label: Text('Verwerfen')),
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
          section(Icons.warning_amber, Colors.orange, '${skipped.length} nicht in $_name verfügbar', [
            Text('Nicht zugeordnet oder dort nicht abspielbar. Zuordnen lässt sich in der Prüfliste.', style: muted),
            for (final r in skipped.take(200)) Text('${r.title} – ${r.artists}', style: muted),
          ]),
        if (p.firstLink)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _confirmed,
            onChanged: (v) => setState(() => _confirmed = v ?? false),
            title: Text('Die vorhandene Playlist in $_name darf an diese angepasst werden.'),
          ),
        const SizedBox(height: 4),
        Text('Vorher wird automatisch ein Backup angelegt.', style: muted),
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
        title: const Text('Sync-Protokoll'),
        content: SizedBox(
          width: 560,
          child: runs.isEmpty
              ? const Text('Noch keine Sync-Vorgänge.')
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
                        title: Text('${formatWhen(r.startedAt)} · +${r.added} −${r.removed}'),
                        subtitle: r.log == null || r.log!.isEmpty ? null : Text(r.log!, maxLines: 2),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        childrenPadding: const EdgeInsets.only(left: 40, bottom: 8),
                        children: [
                          if (r.unavailable.isEmpty) Text('Alle Songs übertragen.', style: muted),
                          if (r.unavailable.isNotEmpty) Text('Nicht übertragen:', style: muted),
                          for (final u in r.unavailable) Text(u, style: muted),
                        ],
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen'))],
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
      title: Text('Lieblingssongs nach $_name'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text('Fehler: $_error', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_done != null) Text('$_done Lieblingssong(s) in $_name gespeichert.'),
            if (p != null && _done == null) ...[
              Text(p.toAdd.isEmpty
                  ? 'Alle zugeordneten Lieblingssongs sind schon in $_name gespeichert.'
                  : '${p.toAdd.length} Lieblingssong(s) aus anderen Diensten werden in $_name gespeichert, '
                      'älteste zuerst. Entfernt wird nichts.'),
              if (p.unresolved.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('${p.unresolved.length} Song(s) sind $_name noch nicht zugeordnet '
                      '(erst abgleichen).', style: muted),
                ),
            ],
          ],
        ),
      ),
      actions: [
        if (_done == null)
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Abbrechen')),
        if (_done == null)
          FilledButton(
            onPressed: _busy || p == null || p.toAdd.isEmpty ? null : _run,
            child: const Text('Übertragen'),
          ),
        if (_done != null) FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Fertig')),
      ],
    );
  }
}
