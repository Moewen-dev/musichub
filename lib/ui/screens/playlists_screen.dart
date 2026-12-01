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
import '../../l10n/l10n.dart';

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

  String _count(int n) => context.l10n.playlistCount(n);

  String _origin(PlaylistRow p) => switch (p.originService) {
        'spotify' => context.l10n.originSpotify,
        'spotify-export' => context.l10n.originSpotifyExport,
        'tidal' => context.l10n.originTidal,
        null => context.l10n.originOwn,
        final other => other,
      };

  Future<void> _create() async {
    final name = await showNameDialog(context, title: context.l10n.newPlaylist, confirm: context.l10n.create);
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
        final name = await showNameDialog(context, title: context.l10n.renamePlaylist, initial: p.name);
        if (name != null) _editor.rename(p.id, name);
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: context.l10n.deleteNamedTitle(p.name),
          text: context.l10n.deletePlaylistText,
          action: context.l10n.delete,
        );
        if (ok) {
          _editor.delete(p.id);
          if (mounted) showUndoSnackBar(context, widget.services, context.l10n.deletedNamed(p.name));
        }
      case 'copy':
        final name = await showNameDialog(context, title: context.l10n.copyAsOwnPlaylist, initial: p.name, confirm: context.l10n.copy);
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
        title: Text(context.l10n.moveToFolderTitle(p.name)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(create),
            child: ListTile(leading: const Icon(Icons.create_new_folder_outlined), title: Text(context.l10n.newFolderEllipsis)),
          ),
          if (p.folderId != null)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(none),
              child: ListTile(leading: const Icon(Icons.vertical_align_top), title: Text(context.l10n.noFolder)),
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
      final name = await showNameDialog(context, title: context.l10n.newFolder, confirm: context.l10n.create);
      if (name == null) return;
      folderId = _editor.createFolder(name);
    }
    _editor.moveToFolder(p.id, folderId);
  }

  Future<void> _createFolder() async {
    final name = await showNameDialog(context, title: context.l10n.newFolder, confirm: context.l10n.create);
    if (name == null) return;
    _editor.createFolder(name);
    _reload();
  }

  Future<void> _onFolderMenu(FolderRow f, String action) async {
    switch (action) {
      case 'rename':
        final name = await showNameDialog(context, title: context.l10n.renameFolder, initial: f.name);
        if (name != null) _editor.renameFolder(f.id, name);
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: context.l10n.deleteFolderTitle(f.name),
          text: context.l10n.deleteFolderText,
          action: context.l10n.delete,
        );
        if (ok) {
          _editor.deleteFolder(f.id);
          if (mounted) showUndoSnackBar(context, widget.services, context.l10n.folderDeleted(f.name));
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
            tooltip: context.l10n.folderActions,
            onSelected: (a) => _onFolderMenu(f, a),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'rename', child: Text(context.l10n.rename)),
              PopupMenuItem(value: 'delete', child: Text(context.l10n.delete)),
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
                  label: Text(context.l10n.newFolder),
                )
              else
                IconButton.outlined(
                  tooltip: context.l10n.newFolder,
                  onPressed: _createFolder,
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
              const SizedBox(width: 8),
              FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: Text(context.l10n.newPlaylist)),
            ],
          ),
        ),
        Expanded(
          child: _playlists.isEmpty && _folders.isEmpty
              ? Center(child: Text(context.l10n.noPlaylistsYet))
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
    final details = [context.l10n.songCount(p.itemCount), _origin(p), if (p.owner != null) context.l10n.byOwner(p.owner!)].join(' · ');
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
        p.readable ? details : '$details\n${context.l10n.playlistNotReadable}',
        maxLines: p.readable ? 1 : 3,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: !p.readable,
      onTap: p.editable || p.itemCount > 0 ? () => _open(p) : null,
      trailing: PopupMenuButton<String>(
        tooltip: context.l10n.playlistActions,
        onSelected: (a) => _onMenu(p, a),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'folder', child: Text(context.l10n.moveToFolderEllipsis)),
          if (p.editable) ...[
            PopupMenuItem(value: 'rename', child: Text(context.l10n.rename)),
            PopupMenuItem(value: 'delete', child: Text(context.l10n.delete)),
          ] else if (p.itemCount > 0)
            PopupMenuItem(value: 'copy', child: Text(context.l10n.copyAsOwnPlaylist)),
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
    showUndoSnackBar(context, widget.services, context.l10n.removedNamed(row.title));
  }

  Future<void> _copy() async {
    final name = await showNameDialog(context, title: context.l10n.copyAsOwnPlaylist, initial: _playlist.name, confirm: context.l10n.copy);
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
          Center(child: Text('${context.l10n.songCount(_rows.length)} · ${formatDuration(total)}', style: muted)),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_playlist.editable)
            MaterialBanner(
              content: Text(
                context.l10n.importedPlaylistHint,
              ),
              actions: [TextButton(onPressed: _copy, child: Text(context.l10n.copyAsOwnPlaylist))],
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
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            context.l10n.playlistEmptyHint,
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
