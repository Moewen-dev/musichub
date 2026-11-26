import '../../core/matching/match_engine.dart';
import '../../core/matching/match_scorer.dart';
import '../../core/model/remote.dart';
import 'spotify_api.dart';

/// Suche in Spotify für die Matching-Engine.
class SpotifyMatchTarget implements MatchTarget {
  SpotifyMatchTarget(this.api);

  final SpotifyApi api;

  @override
  String get service => SpotifyConfig.service;

  @override
  Future<List<RemoteTrack>> byIsrc(String isrc) async {
    final found = await api.searchTracks('isrc:$isrc');
    return found.where((t) => t.isrc == isrc).toList();
  }

  @override
  Future<List<RemoteTrack>> search(MatchInput query) async {
    final title = query.normTitle.base;
    final artist = query.artists.isEmpty ? '' : _quoteSafe(query.artists.first);
    if (title.isEmpty) return const [];
    final strict = await api.searchTracks(
      artist.isEmpty ? 'track:"$title"' : 'track:"$title" artist:"$artist"',
    );
    if (strict.isNotEmpty) return strict;
    // Feldfilter sind streng (andere Schreibweise des Künstlers) → frei suchen.
    return api.searchTracks('$title $artist'.trim());
  }

  static String _quoteSafe(String s) => s.replaceAll('"', ' ').trim();
}
