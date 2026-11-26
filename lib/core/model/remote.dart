/// Daten, wie sie aus einem Dienst (API oder Datenexport) kommen –
/// noch nicht in die eigene Bibliothek übernommen.
library;

class RemoteArtist {
  const RemoteArtist({this.id, required this.name});

  /// Dienst-ID, falls bekannt (beim Datenexport fehlt sie).
  final String? id;
  final String name;
}

class RemoteAlbum {
  const RemoteAlbum({
    this.id,
    required this.title,
    this.artists = const [],
    this.releaseDate,
    this.artworkUrl,
  });

  final String? id;
  final String title;
  final List<RemoteArtist> artists;
  final String? releaseDate;
  final String? artworkUrl;
}

class RemoteTrack {
  const RemoteTrack({
    required this.service,
    required this.id,
    required this.title,
    required this.artists,
    this.version,
    this.album,
    this.durationMs,
    this.isrc,
    this.explicit = false,
    this.available = true,
    this.rawJson,
  });

  final String service;
  final String id;
  final String title;
  final List<RemoteArtist> artists;

  /// Fassung, z. B. „Remastered 2011“ (Tidal liefert sie getrennt vom Titel).
  final String? version;
  final RemoteAlbum? album;
  final int? durationMs;
  final String? isrc;
  final bool explicit;
  final bool available;
  final String? rawJson;

  String get artistNames => artists.map((a) => a.name).join(', ');
}

class RemotePlaylist {
  const RemotePlaylist({
    required this.service,
    required this.id,
    required this.name,
    this.description,
    this.ownerId,
    this.ownerName,
    this.snapshot,
    this.readable = true,
    this.trackCount,
    this.generated = false,
  });

  final String service;
  final String id;
  final String name;
  final String? description;
  final String? ownerId;
  final String? ownerName;

  /// Ändert sich, sobald sich der Inhalt ändert (Spotify: snapshot_id).
  final String? snapshot;

  /// `false`, wenn der Dienst die Inhalte nicht herausgibt.
  final bool readable;
  final int? trackCount;

  /// Vom Dienst automatisch erzeugt (Tidal: Künstler-/Song-Radio, Mix).
  /// Ändert sich laufend und wird nicht importiert.
  final bool generated;
}

/// Ein Eintrag mit Zeitpunkt (Playlist-Eintrag, Like).
class RemoteEntry<T> {
  const RemoteEntry(this.item, [this.addedAt]);
  final T item;
  final DateTime? addedAt;
}
