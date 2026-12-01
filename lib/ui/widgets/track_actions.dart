import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/library/duplicates.dart';
import '../../core/library/library_query.dart';
import '../../core/db/undo.dart';
import '../../core/library/playlist_editor.dart';
import '../../core/matching/match_store.dart';
import 'tag_dialogs.dart';
import '../../l10n/l10n.dart';

/// Snackbar mit „Rückgängig“ für die zuletzt aufgezeichnete Aktion.
void showUndoSnackBar(BuildContext context, AppServices services, String message) {
  final log = UndoLog(services.database);
  final entry = log.last;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      action: entry == null
          ? null
          : SnackBarAction(
              label: context.l10n.undo,
              onPressed: () {
                // Nur, wenn inzwischen nichts anderes passiert ist.
                if (log.last?.id != entry.id) return;
                log.undoLast();
                services.changes.notify();
              },
            ),
    ));
}

/// Strg+Z: letzte Aktion rückgängig machen.
void undoLastAction(BuildContext context, AppServices services) {
  final label = UndoLog(services.database).undoLast();
  if (label != null) services.changes.notify();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(label == null ? context.l10n.nothingToUndo : context.l10n.undoneAction(label)),
    ));
}

/// Dialog: eine Dienst-Fassung als eigenen Song abtrennen.
Future<void> splitTrack(BuildContext context, AppServices services, String trackId) async {
  final finder = DuplicateFinder(services.database);
  final versions = finder.versionsOf(trackId);
  final label = {'spotify': 'Spotify', 'tidal': 'Tidal'};
  final chosen = await showDialog<ServiceVersion>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(context.l10n.splitWhichVersion),
      children: [
        for (final v in versions)
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(v),
            child: ListTile(
              leading: const Icon(Icons.call_split),
              title: Text('${label[v.service] ?? v.service}: ${v.title}'),
              subtitle: Text([v.artists, ?v.album].join(' · ')),
            ),
          ),
      ],
    ),
  );
  if (chosen == null) return;
  finder.split(trackId, chosen.service, chosen.serviceTrackId);
  services.changes.notify();
  if (context.mounted) showUndoSnackBar(context, services, context.l10n.splitDone(chosen.title));
}

/// Fragt einen Namen ab (neue Playlist, umbenennen). `null` = abgebrochen.
Future<String?> showNameDialog(
  BuildContext context, {
  required String title,
  String initial = '',
  String? confirm,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(title: title, initial: initial, confirm: confirm ?? context.l10n.save),
    );

/// Eigener State, damit der Controller erst nach der Schließ-Animation
/// freigegeben wird.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial, required this.confirm});

  final String title;
  final String initial;
  final String confirm;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(labelText: context.l10n.nameLabel),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: _submit, child: Text(widget.confirm)),
        ],
      );
}

/// Sicherheitsabfrage. Gibt `true` zurück, wenn bestätigt.
Future<bool> confirmDialog(BuildContext context, {required String title, required String text, required String action}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// Auswahl einer eigenen Playlist (oder neue anlegen) und Songs anhängen.
/// Gibt den Namen der Ziel-Playlist zurück, `null` = abgebrochen.
Future<String?> addToPlaylist(BuildContext context, AppServices services, List<String> trackIds) async {
  final own = LibraryQuery(services.database).playlists().where((p) => p.editable).toList();
  const newEntry = '\u0000neu';
  final choice = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(context.l10n.addToPlaylistTitle(trackIds.length)),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop(newEntry),
          child: ListTile(leading: const Icon(Icons.add), title: Text(context.l10n.newPlaylistEllipsis)),
        ),
        for (final p in own)
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(p.id),
            child: ListTile(
              leading: const Icon(Icons.queue_music),
              title: Text(p.name),
              subtitle: Text(context.l10n.songCount(p.itemCount)),
            ),
          ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return null;

  final editor = PlaylistEditor(services.database);
  String playlistId;
  String name;
  if (choice == newEntry) {
    final entered = await showNameDialog(context, title: context.l10n.newPlaylist, confirm: context.l10n.create);
    if (entered == null) return null;
    playlistId = editor.create(entered);
    name = entered;
  } else {
    playlistId = choice;
    name = own.firstWhere((p) => p.id == choice).name;
  }
  editor.addTracks(playlistId, trackIds);
  services.changes.notify();
  if (context.mounted) showUndoSnackBar(context, services, context.l10n.addedToPlaylist(name));
  return name;
}

/// Menü (⋮) an einer Songzeile: zu Playlist hinzufügen, anhören, optional
/// aus der aktuellen Playlist entfernen.
class TrackMenu extends StatelessWidget {
  const TrackMenu({super.key, required this.services, required this.row, this.onRemove, this.onChanged});

  final AppServices services;
  final LibraryRow row;

  /// Gesetzt in eigenen Playlists.
  final VoidCallback? onRemove;

  /// Nach Änderungen (z. B. hinzugefügt), damit die Liste neu lädt.
  final VoidCallback? onChanged;

  static const _services = ['spotify', 'tidal'];

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: context.l10n.actions,
      icon: const Icon(Icons.more_vert, size: 20),
      itemBuilder: (context) {
        final store = MatchStore(services.database);
        return [
          PopupMenuItem(
            value: 'add',
            child: ListTile(leading: Icon(Icons.playlist_add), title: Text(context.l10n.addToPlaylistEllipsis)),
          ),
          PopupMenuItem(
            value: 'tags',
            child: ListTile(leading: Icon(Icons.sell_outlined), title: Text(context.l10n.tagsEllipsis)),
          ),
          for (final s in _services)
            if (store.resolve(row.trackId, s) case final id?)
              PopupMenuItem(
                value: 'listen:$s:$id',
                child: ListTile(
                  leading: const Icon(Icons.open_in_new),
                  title: Text(context.l10n.listenIn(s == 'spotify' ? 'Spotify' : 'Tidal')),
                ),
              ),
          if (DuplicateFinder(services.database).versionsOf(row.trackId).length > 1)
            PopupMenuItem(
              value: 'split',
              child: ListTile(leading: Icon(Icons.call_split), title: Text(context.l10n.splitEllipsis)),
            ),
          if (onRemove != null)
            PopupMenuItem(
              value: 'remove',
              child: ListTile(leading: Icon(Icons.remove_circle_outline), title: Text(context.l10n.removeFromPlaylist)),
            ),
        ];
      },
      onSelected: (value) async {
        if (value == 'add') {
          if (await addToPlaylist(context, services, [row.trackId]) != null) onChanged?.call();
        } else if (value == 'split') {
          await splitTrack(context, services, row.trackId);
        } else if (value == 'tags') {
          await editTags(context, services, [row.trackId]);
        } else if (value == 'remove') {
          onRemove?.call();
        } else if (value.startsWith('listen:')) {
          final [_, service, id] = value.split(':');
          await services.openUrl(AppServices.trackUrl(service, id));
        }
      },
    );
  }
}
