import 'dart:async';

import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_query.dart';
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
  final _search = TextEditingController();
  Timer? _debounce;
  StreamSubscription<JobUpdate>? _jobs;
  final _selected = <String>{};
  int? _lastToggled;

  List<LibraryRow> _rows = const [];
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
      _rows = _query.tracks(search: _search.text, sort: _sort, ascending: _ascending);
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
    final id = _rows[index].trackId;
    setState(() {
      final last = _lastToggled;
      if (HardwareKeyboard.instance.isShiftPressed && last != null && last < _rows.length) {
        final (from, to) = last < index ? (last, index) : (index, last);
        for (var i = from; i <= to; i++) {
          _selected.add(_rows[i].trackId);
        }
      } else if (!_selected.remove(id)) {
        _selected.add(id);
      }
      _lastToggled = index;
    });
  }

  Future<void> _addSelection() async {
    // Reihenfolge wie angezeigt.
    final ids = [for (final r in _rows) if (_selected.contains(r.trackId)) r.trackId];
    if (await addToPlaylist(context, widget.services, ids) != null) {
      setState(_selected.clear);
    }
  }

  Widget _selectionBar(ThemeData theme) => Row(
        children: [
          Text('${_selected.length} ausgewählt', style: theme.textTheme.titleSmall),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => setState(() => _selected.addAll(_rows.map((r) => r.trackId))),
            child: Text(_search.text.isEmpty ? 'Alle auswählen' : 'Alle Treffer auswählen'),
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: _addSelection,
            icon: const Icon(Icons.playlist_add),
            label: const Text('Zu Playlist hinzufügen'),
          ),
          IconButton(
            tooltip: 'Auswahl aufheben',
            icon: const Icon(Icons.close),
            onPressed: () => setState(_selected.clear),
          ),
        ],
      );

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
              PopupMenuButton<LibrarySort>(
                tooltip: 'Sortieren',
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
                  child: Row(children: [const Icon(Icons.sort), const SizedBox(width: 4), Text(_sortLabels[_sort]!)]),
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
                      _search.text.isEmpty ? '$_total Songs' : '${_rows.length} von $_total Songs',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                : _selectionBar(theme),
          ),
        ),
        Expanded(
          child: TrackList(
            rows: _rows,
            menu: (r) => TrackMenu(services: widget.services, row: r),
            selected: _selected,
            onToggle: _toggle,
          ),
        ),
      ],
    );
  }
}
