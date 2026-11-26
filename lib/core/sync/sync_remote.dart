import '../model/remote.dart';

/// Ein Eintrag einer Playlist im Zieldienst.
class RemoteItem {
  const RemoteItem(this.trackId, [this.itemId]);

  /// Track-ID im Dienst.
  final String trackId;

  /// Eintrags-ID (Tidal `meta.itemId`), zum gezielten Entfernen/Verschieben.
  final String? itemId;

  @override
  String toString() => itemId == null ? trackId : '$trackId#$itemId';
}

/// Schreibzugriff auf einen Zieldienst für den Sync (Adapter je Dienst).
abstract interface class SyncRemote {
  String get service;

  Future<String> createPlaylist(String name);

  Future<void> renamePlaylist(String playlistId, String name);

  /// Einträge in Reihenfolge des Dienstes.
  Future<List<RemoteItem>> playlistItems(String playlistId);

  /// Fügt ein, vor [beforeItemId] oder (ohne) am Ende.
  Future<void> addItems(String playlistId, List<String> trackIds, {String? beforeItemId});

  Future<void> removeItems(String playlistId, List<RemoteItem> items);

  /// Verschiebt [items] in dieser Reihenfolge vor [beforeItemId].
  Future<void> moveItems(String playlistId, List<RemoteItem> items, {required String beforeItemId});

  /// Details (für Anzeige und Übernahme externer Änderungen).
  Future<List<RemoteTrack>> tracks(List<String> trackIds);

  /// IDs der Lieblingssongs im Dienst.
  Future<Set<String>> favoriteTrackIds();

  /// Fügt Lieblingssongs hinzu (älteste zuerst).
  Future<void> addFavoriteTracks(List<RemoteEntry<String>> tracks);
}
