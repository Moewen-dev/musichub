import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/library/duplicates.dart';
import '../../core/library/library_query.dart';
import '../widgets/track_actions.dart';
import '../widgets/track_list.dart';
import '../../l10n/l10n.dart';

/// Liste vermutlich doppelter Songs mit „Zusammenführen“ und
/// „Keine Duplikate“. Als Teil der Prüfliste eingebunden.
class DuplicatesView extends StatefulWidget {
  const DuplicatesView({super.key, required this.services});

  final AppServices services;

  @override
  State<DuplicatesView> createState() => _DuplicatesViewState();
}

class _DuplicatesViewState extends State<DuplicatesView> {
  late final DuplicateFinder _finder = DuplicateFinder(widget.services.database);
  late final LibraryQuery _query = LibraryQuery(widget.services.database);
  List<DuplicatePair> _pairs = const [];
  Map<String, LibraryRow> _rows = const {};

  /// Gewählter „bleibt“-Song je Paar.
  final _keep = <String, String>{};

  @override
  void initState() {
    super.initState();
    _reload();
    widget.services.changes.addListener(_reload);
  }

  @override
  void dispose() {
    widget.services.changes.removeListener(_reload);
    super.dispose();
  }

  bool _loading = true;
  int _generation = 0;

  /// Sucht im Hintergrund; ältere, noch laufende Suchen werden verworfen.
  Future<void> _reload() async {
    if (!mounted) return;
    final generation = ++_generation;
    setState(() => _loading = true);
    final pairs = await _finder.findInBackground(isolate: widget.services.useIsolates);
    if (!mounted || generation != _generation) return;
    final ids = {for (final p in pairs) ...[p.a, p.b]};
    setState(() {
      _pairs = pairs;
      _rows = {for (final r in _query.tracks(ids: ids)) r.trackId: r};
      _loading = false;
    });
  }

  String _key(DuplicatePair p) => '${p.a}|${p.b}';

  void _merge(DuplicatePair p) {
    final keep = _keep[_key(p)] ?? _finder.preferredKeep(p.a, p.b);
    final remove = keep == p.a ? p.b : p.a;
    _finder.merge(keep, remove);
    widget.services.changes.notify();
    showUndoSnackBar(context, widget.services, context.l10n.mergedSong(_rows[keep]?.title ?? context.l10n.songFallback));
  }

  void _dismiss(DuplicatePair p) {
    _finder.dismiss(p.a, p.b);
    widget.services.changes.notify();
    showUndoSnackBar(context, widget.services, context.l10n.markedNoDuplicates);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading && _pairs.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 12),
          Text(context.l10n.searchingDuplicates),
        ]),
      );
    }
    if (_pairs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          context.l10n.noDuplicatesFound,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in _pairs)
          if (_rows[p.a] != null && _rows[p.b] != null) _card(context, p),
      ],
    );
  }

  Widget _card(BuildContext context, DuplicatePair p) {
    final theme = Theme.of(context);
    final keep = _keep[_key(p)] ?? _finder.preferredKeep(p.a, p.b);
    Widget option(String id) {
      final r = _rows[id]!;
      return RadioListTile<String>(
        value: id,
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(r.title),
        subtitle: Text([r.artists, ?r.album, formatDuration(r.durationMs)].where((s) => s.isNotEmpty).join(' · ')),
        secondary: Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (final s in r.services.toList()..sort()) ServiceBadge(s)],
        ),
      );
    }

    return Card(
      key: ValueKey(_key(p)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.duplicateHeader((p.score * 100).round(), p.reason),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            RadioGroup<String>(
              groupValue: keep,
              onChanged: (v) => setState(() => _keep[_key(p)] = v!),
              child: Column(children: [option(p.a), option(p.b)]),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => _dismiss(p), child: Text(context.l10n.notDuplicates)),
                const SizedBox(width: 8),
                FilledButton.tonal(onPressed: () => _merge(p), child: Text(context.l10n.merge)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
