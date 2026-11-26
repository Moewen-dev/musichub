import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/db/undo.dart';
import '../../core/library/tags.dart';
import 'track_actions.dart';

/// Kleines farbiges Etikett für einen Tag.
class TagChip extends StatelessWidget {
  const TagChip(this.name, this.color, {super.key});

  final String name;
  final int color;

  @override
  Widget build(BuildContext context) {
    final c = Color(color);
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
      child: Text(name, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
    );
  }
}

/// Tags für einen oder mehrere Songs setzen. Bei mehreren Songs zeigt ein
/// halb gefülltes Kästchen „nur ein Teil hat den Tag“.
Future<void> editTags(BuildContext context, AppServices services, List<String> trackIds) async {
  final editor = TagEditor(services.database);
  final result = await showDialog<Map<String, bool>>(
    context: context,
    builder: (_) => _TagDialog(editor: editor, trackIds: trackIds),
  );
  if (result == null || result.isEmpty) return;
  UndoLog(services.database).record(trackIds.length == 1 ? 'Tags geändert' : 'Tags von ${trackIds.length} Songs geändert', () {
    result.forEach((tagId, on) => on ? editor.tag(tagId, trackIds) : editor.untag(tagId, trackIds));
  });
  services.changes.notify();
  if (context.mounted) showUndoSnackBar(context, services, 'Tags aktualisiert');
}

class _TagDialog extends StatefulWidget {
  const _TagDialog({required this.editor, required this.trackIds});

  final TagEditor editor;
  final List<String> trackIds;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  final _newTag = TextEditingController();
  late List<TagRow> _tags;

  /// Wie viele der Songs den Tag anfangs hatten.
  late Map<String, int> _initial;

  /// Änderungen: Tag-ID → an/aus.
  final _changes = <String, bool>{};

  @override
  void initState() {
    super.initState();
    _tags = widget.editor.tags();
    _initial = {};
    for (final id in widget.trackIds) {
      for (final t in widget.editor.tagsOf(id)) {
        _initial[t] = (_initial[t] ?? 0) + 1;
      }
    }
  }

  @override
  void dispose() {
    _newTag.dispose();
    super.dispose();
  }

  bool? _state(String tagId) {
    if (_changes.containsKey(tagId)) return _changes[tagId];
    final n = _initial[tagId] ?? 0;
    return n == 0 ? false : (n == widget.trackIds.length ? true : null);
  }

  void _add() {
    final name = _newTag.text.trim();
    if (name.isEmpty) return;
    final id = widget.editor.create(name);
    setState(() {
      _tags = widget.editor.tags();
      _changes[id] = true;
      _newTag.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.trackIds.length == 1 ? 'Tags' : 'Tags für ${widget.trackIds.length} Songs'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newTag,
                    decoration: const InputDecoration(labelText: 'Neuer Tag', isDense: true),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                IconButton(tooltip: 'Tag anlegen', onPressed: _add, icon: const Icon(Icons.add)),
              ],
            ),
            const SizedBox(height: 8),
            if (_tags.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Noch keine Tags.')),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final t in _tags)
                    CheckboxListTile(
                      dense: true,
                      tristate: widget.trackIds.length > 1,
                      value: _state(t.id),
                      title: Row(children: [TagChip(t.name, t.color)]),
                      // Halb → an → aus.
                      onChanged: (_) => setState(() => _changes[t.id] = _state(t.id) != true),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.of(context).pop(_changes), child: const Text('Fertig')),
      ],
    );
  }
}

/// Tags umbenennen und löschen.
Future<void> manageTags(BuildContext context, AppServices services) => showDialog<void>(
      context: context,
      builder: (_) => _ManageTagsDialog(services: services),
    );

class _ManageTagsDialog extends StatefulWidget {
  const _ManageTagsDialog({required this.services});

  final AppServices services;

  @override
  State<_ManageTagsDialog> createState() => _ManageTagsDialogState();
}

class _ManageTagsDialogState extends State<_ManageTagsDialog> {
  late final TagEditor _editor = TagEditor(widget.services.database);
  late List<TagRow> _tags = _editor.tags();

  void _refresh() {
    setState(() => _tags = _editor.tags());
    widget.services.changes.notify();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tags verwalten'),
      content: SizedBox(
        width: 380,
        child: _tags.isEmpty
            ? const Text('Noch keine Tags. Vergib sie über das Menü ⋮ an einem Song.')
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final t in _tags)
                    ListTile(
                      dense: true,
                      title: Row(children: [TagChip(t.name, t.color)]),
                      subtitle: Text(t.trackCount == 1 ? '1 Song' : '${t.trackCount} Songs'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Umbenennen',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () async {
                              final name = await showNameDialog(context, title: 'Tag umbenennen', initial: t.name);
                              if (name == null) return;
                              _editor.rename(t.id, name);
                              _refresh();
                            },
                          ),
                          IconButton(
                            tooltip: 'Löschen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final ok = await confirmDialog(
                                context,
                                title: 'Tag „${t.name}“ löschen?',
                                text: 'Der Tag wird von allen Songs entfernt. Die Songs bleiben erhalten.',
                                action: 'Löschen',
                              );
                              if (!ok) return;
                              _editor.delete(t.id);
                              _refresh();
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Schließen'))],
    );
  }
}
