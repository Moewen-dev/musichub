import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/library_query.dart';
import '../widgets/track_list.dart';

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  late final LibraryQuery _query = LibraryQuery(widget.services.database);
  List<PlaylistRow> _playlists = const [];
  StreamSubscription<JobUpdate>? _jobs;

  @override
  void initState() {
    super.initState();
    _reload();
    _jobs = widget.services.jobs.updates.where((u) => u.status == JobStatus.done).listen((_) => _reload());
  }

  void _reload() {
    if (mounted) setState(() => _playlists = _query.playlists());
  }

  @override
  void dispose() {
    _jobs?.cancel();
    super.dispose();
  }

  String _origin(PlaylistRow p) => switch (p.originService) {
        'spotify' => 'Spotify',
        'spotify-export' => 'Spotify-Datenexport',
        'tidal' => 'Tidal',
        null => 'Eigene',
        final other => other,
      };

  @override
  Widget build(BuildContext context) {
    if (_playlists.isEmpty) {
      return const Center(child: Text('Noch keine Playlists. Importiere sie über die Einstellungen.'));
    }
    final theme = Theme.of(context);
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _playlists.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, i) {
        final p = _playlists[i];
        final details = [
          '${p.itemCount} Songs',
          _origin(p),
          if (p.owner != null) 'von ${p.owner}',
        ].join(' · ');
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.secondaryContainer,
            child: Icon(p.readable ? Icons.queue_music : Icons.lock_outline),
          ),
          title: Text(p.name),
          subtitle: Text(
            p.readable
                ? details
                : '$details\nInhalte per API nicht lesbar – in Spotify in eine eigene Playlist kopieren',
          ),
          isThreeLine: !p.readable,
          onTap: p.itemCount == 0
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => _PlaylistDetail(query: _query, playlist: p),
                  )),
        );
      },
    );
  }
}

class _PlaylistDetail extends StatelessWidget {
  const _PlaylistDetail({required this.query, required this.playlist});

  final LibraryQuery query;
  final PlaylistRow playlist;

  @override
  Widget build(BuildContext context) {
    final rows = query.tracks(playlistId: playlist.id);
    return Scaffold(
      appBar: AppBar(title: Text(playlist.name)),
      body: TrackList(rows: rows, numbered: true),
    );
  }
}
