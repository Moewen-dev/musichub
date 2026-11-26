import 'package:material_ui/material_ui.dart';

import '../../core/library/library_query.dart';

String formatDuration(int? ms) {
  if (ms == null) return '';
  final s = ms ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Virtualisierte Songliste (nur sichtbare Zeilen werden gebaut).
class TrackList extends StatelessWidget {
  const TrackList({super.key, required this.rows, this.numbered = false});

  final List<LibraryRow> rows;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ListView.builder(
      itemCount: rows.length,
      itemExtent: 56,
      itemBuilder: (context, i) {
        final r = rows[i];
        return ListTile(
          dense: true,
          leading: numbered
              ? SizedBox(width: 32, child: Text('${i + 1}', textAlign: TextAlign.right, style: muted))
              : null,
          title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [r.artists, if (r.album != null) r.album].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in r.services.toList()..sort()) _ServiceBadge(s),
              const SizedBox(width: 12),
              SizedBox(width: 40, child: Text(formatDuration(r.durationMs), textAlign: TextAlign.right, style: muted)),
            ],
          ),
        );
      },
    );
  }
}

class _ServiceBadge extends StatelessWidget {
  const _ServiceBadge(this.service);
  final String service;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (service) {
      'spotify' => ('S', const Color(0xFF1DB954)),
      'tidal' => ('T', const Color(0xFF00C8C8)),
      _ => (service.substring(0, 1).toUpperCase(), Colors.grey),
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
