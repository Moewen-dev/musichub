import 'dart:async';

import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_query.dart';
import '../../core/library/tags.dart';
import '../theme.dart';
import '../widgets/tag_dialogs.dart';
import '../widgets/track_actions.dart';
import '../widgets/track_list.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.services, required this.onOpenSettings});

  final AppServices services;
  final VoidCallback onOpenSettings;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final LibraryQuery _query = LibraryQuery(widget.services.database);
  late final TagEditor _tagEditor = TagEditor(widget.services.database);
  Map<String, TagRow> _tags = const {};
  String? _tagFilter;
  final _search = TextEditingController();
  Timer? _debounce;
  StreamSubscription<JobUpdate>? _jobs;
  final _selected = <String>{};
  int? _lastToggled;

  late PagedTracks _tracks = PagedTracks(_query, const []);
  int _total = 0;
  LibrarySort _sort = LibrarySort.artist;
  bool _ascending = true;

  static const _sortLabels = {
    LibrarySort.artist: 'Künstler',
    LibrarySort.title: 'Titel',
    LibrarySort.album: 'Album',
    LibrarySort.duration: 'Dauer',
    LibrarySort.added: 'Hinzugefügt',
  };

  @override
  void initState() {
    super.initState();
    _reload();
    // Nach abgeschlossenen Importen neu laden.
    _jobs = widget.services.jobs.updates
        .where((u) => u.status == JobStatus.done)
        .listen((_) => _reload());
    widget.services.changes.addListener(_reload);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _total = _query.trackCount();
      _tags = {for (final t in _tagEditor.tags()) t.id: t};
      if (_tagFilter != null && !_tags.containsKey(_tagFilter)) _tagFilter = null;
      _tracks = PagedTracks(
        _query,
        _query.trackIds(search: _search.text, sort: _sort, ascending: _ascending, tagId: _tagFilter),
      );
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _reload);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _jobs?.cancel();
    widget.services.changes.removeListener(_reload);
    _search.dispose();
    super.dispose();
  }

  /// Klick: einzeln umschalten. Shift+Klick: Bereich ab dem letzten Klick.
  void _toggle(int index) {
    final ids = _tracks.ids;
    final id = ids[index];
    setState(() {
      final last = _lastToggled;
      if (HardwareKeyboard.instance.isShiftPressed && last != null && last < ids.length) {
        final (from, to) = last < index ? (last, index) : (index, last);
        for (var i = from; i <= to; i++) {
          _selected.add(ids[i]);
        }
      } else if (!_selected.remove(id)) {
        _selected.add(id);
      }
      _lastToggled = index;
    });
  }

  Future<void> _addSelection() async {
    // Reihenfolge wie angezeigt.
    final ids = [for (final id in _tracks.ids) if (_selected.contains(id)) id];
    if (await addToPlaylist(context, widget.services, ids) != null) {
      setState(_selected.clear);
    }
  }

  static const _manage = '\u0000verwalten', _all = '\u0000alle';

  Widget _tagFilterButton(ThemeData theme) {
    final active = _tagFilter == null ? null : _tags[_tagFilter];
    return PopupMenuButton<String>(
      tooltip: 'Nach Tag filtern',
      onSelected: (v) async {
        if (v == _manage) {
          await manageTags(context, widget.services);
          _reload();
          return;
        }
        _tagFilter = v == _all ? null : v;
        _reload();
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: _all, child: Text('Alle Songs')),
        for (final t in _tags.values)
          PopupMenuItem(value: t.id, child: Row(children: [TagChip(t.name, t.color), const SizedBox(width: 8), Text('${t.trackCount}')])),
        const PopupMenuDivider(),
        const PopupMenuItem(value: _manage, child: Text('Tags verwalten …')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          Icon(Icons.sell_outlined, color: active == null ? null : Color(active.color)),
          if (active != null || isWideLayout(context)) ...[
            const SizedBox(width: 4),
            Text(active?.name ?? 'Tags'),
          ],
        ]),
      ),
    );
  }

  /// Auswahlleiste. Unter 1000 px Breite nur Symbole mit Tooltip.
  Widget _selectionBar(ThemeData theme) => LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxWidth < 1000;
        final selectedIds = [for (final id in _tracks.ids) if (_selected.contains(id)) id];
        void selectAll() => setState(() => _selected.addAll(_tracks.ids));
        final allLabel = _search.text.isEmpty && _tagFilter == null ? 'Alle auswählen' : 'Alle Treffer auswählen';
        return Row(
          children: [
            Text('${_selected.length} ausgewählt', style: theme.textTheme.titleSmall),
            const SizedBox(width: 8),
            if (compact)
              IconButton(tooltip: allLabel, icon: const Icon(Icons.select_all), onPressed: selectAll)
            else
              TextButton(onPressed: selectAll, child: Text(allLabel)),
            const Spacer(),
            if (compact) ...[
              IconButton(
                tooltip: 'Tags …',
                icon: const Icon(Icons.sell_outlined),
                onPressed: () => editTags(context, widget.services, selectedIds),
              ),
              IconButton.filled(
                tooltip: 'Zu Playlist hinzufügen',
                icon: const Icon(Icons.playlist_add),
                onPressed: _addSelection,
              ),
            ] else ...[
              OutlinedButton.icon(
                onPressed: () => editTags(context, widget.services, selectedIds),
                icon: const Icon(Icons.sell_outlined),
                label: const Text('Tags …'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _addSelection,
                icon: const Icon(Icons.playlist_add),
                label: const Text('Zu Playlist hinzufügen'),
              ),
            ],
            IconButton(
              tooltip: 'Auswahl aufheben',
              icon: const Icon(Icons.close),
              onPressed: () => setState(_selected.clear),
            ),
          ],
        );
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_total == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.library_music, size: 64, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Deine Bibliothek ist noch leer', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text(
                'Verbinde Spotify oder importiere deinen Spotify-Datenexport.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: widget.onOpenSettings,
                icon: const Icon(Icons.link),
                label: const Text('Zu den Einstellungen'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: _onSearch,
                  decoration: InputDecoration(
                    hintText: 'Titel, Künstler oder Album suchen',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Suche leeren',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _search.clear();
                              _reload();
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _tagFilterButton(theme),
              PopupMenuButton<LibrarySort>(
                tooltip: 'Sortieren: ${_sortLabels[_sort]}',
                initialValue: _sort,
                onSelected: (s) {
                  _sort = s;
                  _reload();
                },
                itemBuilder: (_) => [
                  for (final e in _sortLabels.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    const Icon(Icons.sort),
                    if (isWideLayout(context)) ...[const SizedBox(width: 4), Text(_sortLabels[_sort]!)],
                  ]),
                ),
              ),
              IconButton(
                tooltip: _ascending ? 'Aufsteigend' : 'Absteigend',
                icon: Icon(_ascending ? Icons.arrow_upward : Icons.arrow_downward),
                onPressed: () {
                  _ascending = !_ascending;
                  _reload();
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: 40,
            child: _selected.isEmpty
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _search.text.isEmpty && _tagFilter == null ? '$_total Songs' : '${_tracks.length} von $_total Songs',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                : _selectionBar(theme),
          ),
        ),
        Expanded(
          child: TrackList(
            count: _tracks.length,
            rowAt: _tracks.row,
            menu: (r) => TrackMenu(services: widget.services, row: r),
            selected: _selected,
            onToggle: _toggle,
            tags: _tags,
          ),
        ),
      ],
    );
  }
}
