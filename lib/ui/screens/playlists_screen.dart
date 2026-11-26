import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_query.dart';
import '../../core/library/playlist_editor.dart';
import '../theme.dart';
import '../widgets/sync_widgets.dart';
import '../widgets/track_actions.dart';
import '../widgets/track_list.dart';

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  late final LibraryQuery _query = LibraryQuery(widget.services.database);
  late final PlaylistEditor _editor = PlaylistEditor(widget.services.database);
  List<PlaylistRow> _playlists = const [];
  List<FolderRow> _folders = const [];
  StreamSubscription<JobUpdate>? _jobs;

  @override
  void initState() {
    super.initState();
    _reload();
    _jobs = widget.services.jobs.updates.where((u) => u.status == JobStatus.done).listen((_) => _reload());
    widget.services.changes.addListener(_reload);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _playlists = _query.playlists();
      _folders = _query.folders();
    });
  }

  @override
  void dispose() {
    _jobs?.cancel();
    widget.services.changes.removeListener(_reload);
    super.dispose();
  }

  static String _count(int n) => n == 1 ? '1 Playlist' : '$n Playlists';

  String _origin(PlaylistRow p) => switch (p.originService) {
        'spotify' => 'aus Spotify',
        'spotify-export' => 'aus Spotify-Datenexport',
        'tidal' => 'aus Tidal',
        null => 'Eigene',
        final other => other,
      };

  Future<void> _create() async {
    final name = await showNameDialog(context, title: 'Neue Playlist', confirm: 'Anlegen');
    if (name == null) return;
    final id = _editor.create(name);
    _reload();
    await _open(_playlists.firstWhere((p) => p.id == id));
  }

  Future<void> _open(PlaylistRow p) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlaylistDetail(services: widget.services, playlistId: p.id),
    ));
    _reload();
  }

  Future<void> _onMenu(PlaylistRow p, String action) async {
    switch (action) {
      case 'rename':
        final name = await showNameDialog(context, title: 'Playlist umbenennen', initial: p.name);
        if (name != null) _editor.rename(p.id, name);
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: '„${p.name}“ löschen?',
          text: 'Die Playlist wird gelöscht. Die Songs bleiben in deiner Bibliothek.',
          action: 'Löschen',
        );
        if (ok) {
          _editor.delete(p.id);
          if (mounted) showUndoSnackBar(context, widget.services, '„${p.name}“ gelöscht');
        }
      case 'copy':
        final name = await showNameDialog(context, title: 'Als eigene Playlist kopieren', initial: p.name, confirm: 'Kopieren');
        if (name != null) _editor.copyAsOwn(p.id, name);
      case 'folder':
        await _chooseFolder(p);
    }
    _reload();
  }

  Future<void> _chooseFolder(PlaylistRow p) async {
    const none = '\u0000keiner', create = '\u0000neu';
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('„${p.name}“ verschieben nach'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(create),
            child: const ListTile(leading: Icon(Icons.create_new_folder_outlined), title: Text('Neuer Ordner …')),
          ),
          if (p.folderId != null)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(none),
              child: const ListTile(leading: Icon(Icons.vertical_align_top), title: Text('Kein Ordner (oberste Ebene)')),
            ),
          for (final f in _folders)
            if (f.id != p.folderId)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(f.id),
                child: ListTile(leading: const Icon(Icons.folder_outlined), title: Text(f.name)),
              ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    var folderId = choice == none ? null : choice;
    if (choice == create) {
      final name = await showNameDialog(context, title: 'Neuer Ordner', confirm: 'Anlegen');
      if (name == null) return;
      folderId = _editor.createFolder(name);
    }
    _editor.moveToFolder(p.id, folderId);
  }

  Future<void> _createFolder() async {
    final name = await showNameDialog(context, title: 'Neuer Ordner', confirm: 'Anlegen');
    if (name == null) return;
    _editor.createFolder(name);
    _reload();
  }

  Future<void> _onFolderMenu(FolderRow f, String action) async {
    switch (action) {
      case 'rename':
        final name = await showNameDialog(context, title: 'Ordner umbenennen', initial: f.name);
        if (name != null) _editor.renameFolder(f.id, name);
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: 'Ordner „${f.name}“ löschen?',
          text: 'Die Playlists darin bleiben erhalten und stehen danach wieder auf oberster Ebene.',
          action: 'Löschen',
        );
        if (ok) {
          _editor.deleteFolder(f.id);
          if (mounted) showUndoSnackBar(context, widget.services, 'Ordner „${f.name}“ gelöscht');
        }
    }
    _reload();
  }

  List<Widget> _entries(BuildContext context) {
    final byFolder = <String?, List<PlaylistRow>>{};
    for (final p in _playlists) {
      byFolder.putIfAbsent(p.folderId, () => []).add(p);
    }
    return [
      for (final f in _folders)
        ExpansionTile(
          key: PageStorageKey('folder-${f.id}'),
          leading: const Icon(Icons.folder_outlined),
          title: Text(f.name),
          subtitle: Text(_count(byFolder[f.id]?.length ?? 0)),
          initiallyExpanded: true,
          childrenPadding: const EdgeInsets.only(left: 24),
          trailing: PopupMenuButton<String>(
            tooltip: 'Ordner-Aktionen',
            onSelected: (a) => _onFolderMenu(f, a),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Umbenennen')),
              PopupMenuItem(value: 'delete', child: Text('Löschen')),
            ],
          ),
          children: [for (final p in byFolder[f.id] ?? const <PlaylistRow>[]) _tile(context, p)],
        ),
      for (final p in byFolder[null] ?? const <PlaylistRow>[]) _tile(context, p),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(child: Text(_count(_playlists.length), style: theme.textTheme.titleMedium)),
              if (isWideLayout(context))
                OutlinedButton.icon(
                  onPressed: _createFolder,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: const Text('Neuer Ordner'),
                )
              else
                IconButton.outlined(
                  tooltip: 'Neuer Ordner',
                  onPressed: _createFolder,
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
              const SizedBox(width: 8),
              FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Neue Playlist')),
            ],
          ),
        ),
        Expanded(
          child: _playlists.isEmpty && _folders.isEmpty
              ? const Center(child: Text('Noch keine Playlists. Lege eine an oder importiere sie über die Einstellungen.'))
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: _entries(context),
                ),
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, PlaylistRow p) {
    final theme = Theme.of(context);
    final details = ['${p.itemCount} Songs', _origin(p), if (p.owner != null) 'von ${p.owner}'].join(' · ');
    return ListTile(
      // Eigene Playlists in Bernstein, importierte in der Farbe ihres Dienstes.
      leading: CircleAvatar(
        backgroundColor: p.editable
            ? theme.colorScheme.primaryContainer
            : Hub.service(p.originService!).withValues(alpha: 0.16),
        foregroundColor: p.editable ? Hub.amber : Hub.service(p.originService!),
        child: Icon(!p.readable ? Icons.lock_outline : (p.editable ? Icons.edit_note : Icons.queue_music)),
      ),
      title: Text(p.name),
      subtitle: Text(
        p.readable ? details : '$details\nInhalte per API nicht lesbar – in Spotify in eine eigene Playlist kopieren',
        maxLines: p.readable ? 1 : 3,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: !p.readable,
      onTap: p.editable || p.itemCount > 0 ? () => _open(p) : null,
      trailing: PopupMenuButton<String>(
        tooltip: 'Playlist-Aktionen',
        onSelected: (a) => _onMenu(p, a),
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'folder', child: Text('In Ordner verschieben …')),
          if (p.editable) ...[
            const PopupMenuItem(value: 'rename', child: Text('Umbenennen')),
            const PopupMenuItem(value: 'delete', child: Text('Löschen')),
          ] else if (p.itemCount > 0)
            const PopupMenuItem(value: 'copy', child: Text('Als eigene Playlist kopieren')),
        ],
      ),
    );
  }
}

/// Inhalt einer Playlist. Eigene Playlists: Drag & Drop und Entfernen.
/// Importierte: nur lesen, mit Hinweis und „Kopie anlegen“.
class PlaylistDetail extends StatefulWidget {
  const PlaylistDetail({super.key, required this.services, required this.playlistId});

  final AppServices services;
  final String playlistId;

  @override
  State<PlaylistDetail> createState() => _PlaylistDetailState();
}

class _PlaylistDetailState extends State<PlaylistDetail> {
  late final LibraryQuery _query = LibraryQuery(widget.services.database);
  late final PlaylistEditor _editor = PlaylistEditor(widget.services.database);
  late PlaylistRow _playlist;
  List<LibraryRow> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
    widget.services.changes.addListener(_reload);
  }

  @override
  void dispose() {
    widget.services.changes.removeListener(_reload);
    super.dispose();
  }

  bool _load() {
    final p = _query.playlists().where((p) => p.id == widget.playlistId).firstOrNull;
    if (p == null) return false;
    _playlist = p;
    _rows = _query.tracks(playlistId: widget.playlistId);
    return true;
  }

  void _reload() {
    if (!mounted) return;
    var exists = true;
    setState(() => exists = _load());
    // Playlist gibt es nicht mehr (z. B. „angelegt“ rückgängig gemacht).
    if (!exists) Navigator.of(context).maybePop();
  }

  void _reorder(int oldIndex, int newIndex) {
    if (newIndex == oldIndex) return;
    final row = _rows[oldIndex];
    setState(() {
      _rows = [..._rows]..removeAt(oldIndex)..insert(newIndex, row);
    });
    _editor.move(widget.playlistId, row.itemId!, newIndex);
  }

  void _remove(LibraryRow row) {
    _editor.removeItems(widget.playlistId, [row.itemId!]);
    _reload();
    showUndoSnackBar(context, widget.services, '„${row.title}“ entfernt');
  }

  Future<void> _copy() async {
    final name = await showNameDialog(context, title: 'Als eigene Playlist kopieren', initial: _playlist.name, confirm: 'Kopieren');
    if (name == null || !mounted) return;
    final id = _editor.copyAsOwn(widget.playlistId, name);
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => PlaylistDetail(services: widget.services, playlistId: id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final total = _rows.fold<int>(0, (s, r) => s + (r.durationMs ?? 0));
    return Scaffold(
      appBar: AppBar(
        title: Text(_playlist.name),
        actions: [
          Center(child: Text('${_rows.length} Songs · ${formatDuration(total)}', style: muted)),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_playlist.editable)
            MaterialBanner(
              content: const Text(
                'Importierte Playlist: wird bei jedem Import aus dem Dienst übernommen. '
                'Zum Bearbeiten eine eigene Kopie anlegen.',
              ),
              actions: [TextButton(onPressed: _copy, child: const Text('Als eigene Playlist kopieren'))],
            ),
          SyncPanel(key: ValueKey(_playlist.id), services: widget.services, playlist: _playlist),
          const Divider(height: 1),
          Expanded(child: _playlist.editable ? _editableList(muted) : _readOnlyList()),
        ],
      ),
    );
  }

  Widget _readOnlyList() => TrackList.fromRows(
        _rows,
        numbered: true,
        menu: (r) => TrackMenu(services: widget.services, row: r),
      );

  Widget _editableList(TextStyle? muted) {
    if (_rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Noch leer. Füge Songs in der Bibliothek über das Menü ⋮ → „Zu Playlist hinzufügen“ hinzu.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: _rows.length,
      onReorderItem: _reorder, // newIndex ist bereits ohne das verschobene Element
      itemBuilder: (context, i) {
        final r = _rows[i];
        return ListTile(
          key: ValueKey(r.itemId),
          dense: true,
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReorderableDragStartListener(
                index: i,
                child: const MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Padding(padding: EdgeInsets.all(4), child: Icon(Icons.drag_indicator, size: 20)),
                ),
              ),
              SizedBox(width: 28, child: Text('${i + 1}', textAlign: TextAlign.right, style: muted)),
            ],
          ),
          title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text([r.artists, ?r.album].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in r.services.toList()..sort()) ServiceBadge(s),
              const SizedBox(width: 12),
              SizedBox(width: 40, child: Text(formatDuration(r.durationMs), textAlign: TextAlign.right, style: muted)),
              TrackMenu(services: widget.services, row: r, onRemove: () => _remove(r), onChanged: _reload),
            ],
          ),
        );
      },
    );
  }
}
