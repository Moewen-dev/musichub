import '../../core/model/remote.dart';
import '../../core/sync/sync_remote.dart';
import 'tidal_api.dart';

/// Tidal als Sync-Ziel (M6).
class TidalSyncRemote implements SyncRemote {
  TidalSyncRemote(this.api);

  final TidalApi api;
  TidalUser? _me;

  Future<TidalUser> _user() async => _me ??= await api.me();

  @override
  String get service => TidalConfig.service;

  @override
  Future<String> createPlaylist(String name) => api.createPlaylist(name);

  @override
  Future<void> renamePlaylist(String playlistId, String name) => api.renamePlaylist(playlistId, name);

  @override
  Future<List<RemoteItem>> playlistItems(String playlistId) async {
    final items = <RemoteItem>[];
    await for (final r in api.playlistItems(playlistId, await _user())) {
      if (r.type == 'tracks') items.add(RemoteItem(r.id, r.itemId));
    }
    return items;
  }

  @override
  Future<void> addItems(String playlistId, List<String> trackIds, {String? beforeItemId}) =>
      api.addPlaylistItems(playlistId, trackIds, beforeItemId: beforeItemId);

  @override
  Future<void> removeItems(String playlistId, List<RemoteItem> items) =>
      api.removePlaylistItems(playlistId, [for (final i in items) TidalRef('tracks', i.trackId, null, itemId: i.itemId)]);

  @override
  Future<void> moveItems(String playlistId, List<RemoteItem> items, {required String beforeItemId}) =>
      api.movePlaylistItems(
        playlistId,
        [for (final i in items) TidalRef('tracks', i.trackId, null, itemId: i.itemId)],
        beforeItemId: beforeItemId,
      );

  @override
  Future<List<RemoteTrack>> tracks(List<String> trackIds) async => api.tracks(trackIds, await _user());

  @override
  Future<Set<String>> favoriteTrackIds() async {
    final ids = <String>{};
    await for (final r in api.favoriteTracks()) {
      ids.add(r.id);
    }
    return ids;
  }

  @override
  Future<void> addFavoriteTracks(List<RemoteEntry<String>> tracks) => api.addFavoriteTracks(tracks);
}
