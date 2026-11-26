import '../../core/matching/match_engine.dart';
import '../../core/matching/match_scorer.dart';
import '../../core/model/remote.dart';
import 'tidal_api.dart';

/// Suche in Tidal für die Matching-Engine.
class TidalMatchTarget implements MatchTarget {
  TidalMatchTarget(this.api);

  final TidalApi api;
  Future<TidalUser>? _me;

  @override
  String get service => TidalConfig.service;

  Future<TidalUser> get _user => _me ??= api.me();

  @override
  Future<List<RemoteTrack>> byIsrc(String isrc) async => api.tracksByIsrc(isrc, await _user);

  @override
  Future<List<RemoteTrack>> search(MatchInput query) async {
    final title = query.normTitle.base;
    if (title.isEmpty) return const [];
    final artist = query.artists.isEmpty ? '' : query.artists.first;
    return api.searchTracks('$title $artist'.trim(), await _user);
  }
}
