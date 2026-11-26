import 'package:musichub/core/model/remote.dart';
import 'package:musichub/core/sync/sync_remote.dart';

/// Zieldienst im Speicher, verhält sich wie Tidal (Eintrags-IDs).
class FakeRemote implements SyncRemote {
  final playlists = <String, List<RemoteItem>>{};
  final names = <String, String>{};
  final catalog = <String, RemoteTrack>{};
  final favorites = <RemoteEntry<String>>[];
  var calls = 0;
  var _next = 0;
  int? failAfter;

  void _call() {
    calls++;
    if (failAfter != null && calls > failAfter!) throw StateError('Verbindung weg');
  }

  @override
  String get service => 'tidal';

  @override
  Future<String> createPlaylist(String name) async {
    _call();
    final id = 'pl${_next++}';
    playlists[id] = [];
    names[id] = name;
    return id;
  }

  @override
  Future<void> renamePlaylist(String playlistId, String name) async => names[playlistId] = name;

  @override
  Future<List<RemoteItem>> playlistItems(String playlistId) async => [...playlists[playlistId]!];

  @override
  Future<void> addItems(String playlistId, List<String> trackIds, {String? beforeItemId}) async {
    _call();
    final list = playlists[playlistId]!;
    final fresh = [for (final t in trackIds) RemoteItem(t, 'i${_next++}')];
    if (beforeItemId == null) {
      list.addAll(fresh);
    } else {
      final at = list.indexWhere((i) => i.itemId == beforeItemId);
      if (at < 0) throw StateError('Anker fehlt');
      list.insertAll(at, fresh);
    }
  }

  @override
  Future<void> removeItems(String playlistId, List<RemoteItem> items) async {
    _call();
    final gone = {for (final i in items) i.itemId};
    playlists[playlistId]!.removeWhere((i) => gone.contains(i.itemId));
  }

  @override
  Future<void> moveItems(String playlistId, List<RemoteItem> items, {required String beforeItemId}) async {
    _call();
    final list = playlists[playlistId]!;
    final moving = {for (final i in items) i.itemId};
    final kept = list.where((i) => moving.contains(i.itemId)).toList();
    list.removeWhere((i) => moving.contains(i.itemId));
    final at = list.indexWhere((i) => i.itemId == beforeItemId);
    if (at < 0) throw StateError('Anker fehlt');
    list.insertAll(at, [for (final i in items) kept.firstWhere((k) => k.itemId == i.itemId)]);
  }

  @override
  Future<List<RemoteTrack>> tracks(List<String> trackIds) async => [for (final id in trackIds) ?catalog[id]];

  @override
  Future<Set<String>> favoriteTrackIds() async => {for (final f in favorites) f.item};

  @override
  Future<void> addFavoriteTracks(List<RemoteEntry<String>> tracks) async => favorites.addAll(tracks);

  /// Simuliert eine Änderung direkt in der Tidal-App.
  void externalAdd(String playlistId, String trackId, {int at = -1}) {
    final list = playlists[playlistId]!;
    list.insert(at < 0 ? list.length : at, RemoteItem(trackId, 'x${_next++}'));
  }

  List<String> ids(String playlistId) => [for (final i in playlists[playlistId]!) i.trackId];
}
