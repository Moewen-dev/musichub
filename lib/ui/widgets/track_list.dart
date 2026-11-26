import 'package:material_ui/material_ui.dart';

import '../../core/library/library_query.dart';
import '../../core/library/tags.dart';
import '../theme.dart';
import 'tag_dialogs.dart';

String formatDuration(int? ms) {
  if (ms == null) return '';
  final s = ms ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Virtualisierte Songliste: nur sichtbare Zeilen werden gebaut, Details
/// kommen über [rowAt] (z. B. seitenweise aus [PagedTracks]).
class TrackList extends StatelessWidget {
  const TrackList({
    super.key,
    required this.count,
    required this.rowAt,
    this.numbered = false,
    this.menu,
    this.selected,
    this.onToggle,
    this.tags,
  });

  /// Für kleine, vollständig geladene Listen (z. B. Playlists).
  TrackList.fromRows(
    List<LibraryRow> rows, {
    Key? key,
    bool numbered = false,
    Widget Function(LibraryRow row)? menu,
  }) : this(key: key, count: rows.length, rowAt: (i) => rows[i], numbered: numbered, menu: menu);

  final int count;
  final LibraryRow Function(int index) rowAt;
  final bool numbered;

  /// Optionales Menü am Zeilenende (z. B. [TrackMenu]).
  final Widget Function(LibraryRow row)? menu;

  /// Mehrfachauswahl: ausgewählte Track-IDs und Umschalten per Index.
  /// Mit [onToggle] erscheint vorne ein Kontrollkästchen. Ist schon etwas
  /// ausgewählt, schaltet auch ein Klick auf die Zeile um.
  final Set<String>? selected;
  final void Function(int index)? onToggle;

  /// Alle Tags (ID → Tag), damit vergebene Tags als Etikett erscheinen.
  final Map<String, TagRow>? tags;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontFeatures: Hub.tabular);
    return ListView.builder(
      itemCount: count,
      itemExtent: 56,
      itemBuilder: (context, i) {
        final r = rowAt(i);
        final isSelected = selected?.contains(r.trackId) ?? false;
        return ListTile(
          dense: true,
          selected: isSelected,
          onTap: onToggle != null && (selected?.isNotEmpty ?? false) ? () => onToggle!(i) : null,
          leading: onToggle != null
              ? Checkbox(value: isSelected, onChanged: (_) => onToggle!(i))
              : numbered
                  ? SizedBox(width: 32, child: Text('${i + 1}', textAlign: TextAlign.right, style: muted))
                  : null,
          title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
          subtitle: Text(
            style: muted,
            [r.artists, if (r.album != null) r.album].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tags != null)
                for (final id in r.tagIds.take(3))
                  if (tags![id] case final t?) TagChip(t.name, t.color),
              const SizedBox(width: 4),
              for (final s in r.services.toList()..sort()) ServiceBadge(s),
              const SizedBox(width: 12),
              SizedBox(width: 40, child: Text(formatDuration(r.durationMs), textAlign: TextAlign.right, style: muted)),
              ?menu?.call(r),
            ],
          ),
        );
      },
    );
  }
}

class ServiceBadge extends StatelessWidget {
  const ServiceBadge(this.service, {super.key});
  final String service;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (service) {
      'spotify' => ('S', Hub.spotify),
      'tidal' => ('T', Hub.tidal),
      _ => (service.substring(0, 1).toUpperCase(), Hub.haze),
    };
    return Tooltip(
      message: switch (service) { 'spotify' => 'Spotify', 'tidal' => 'Tidal', _ => service },
      child: Container(
        margin: const EdgeInsets.only(left: 4),
        width: 18,
        height: 18,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
      ),
    );
  }
}
