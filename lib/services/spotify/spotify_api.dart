import 'dart:convert';

import '../../core/model/remote.dart';
import '../../core/net/api_client.dart';
import '../../core/net/oauth.dart';

/// Feste Werte der Spotify-Anbindung.
abstract final class SpotifyConfig {
  static const service = 'spotify';
  static final apiBase = Uri.parse('https://api.spotify.com/v1/');
  static final authorize = Uri.parse('https://accounts.spotify.com/authorize');
  static final token = Uri.parse('https://accounts.spotify.com/api/token');

  /// Muss exakt so im Spotify-Developer-Dashboard eingetragen sein.
  static final redirectUri = Uri.parse('http://127.0.0.1:43821/callback');

  static const scopes = [
    'playlist-read-private',
    'playlist-read-collaborative',
    'playlist-modify-private',
    'playlist-modify-public',
    'user-library-read',
    'user-library-modify',
    'user-follow-read',
  ];

  static OAuthConfig oauth(String clientId) => OAuthConfig(
        authorizeEndpoint: authorize,
        tokenEndpoint: token,
        clientId: clientId,
        redirectUri: redirectUri,
        scopes: scopes,
      );

  /// Spotify-Client-IDs sind 32 Hex-Zeichen.
  static bool isValidClientId(String value) => RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(value.trim());
}

class SpotifyUser {
  const SpotifyUser(this.id, this.displayName);
  final String id;
  final String? displayName;
}

/// Lesender Zugriff auf die Spotify Web API (Development Mode, Stand 02/2026).
class SpotifyApi {
  SpotifyApi(this.client);

  final ApiClient client;
  static const _pageSize = '50';

  Future<SpotifyUser> me() async {
    final json = (await client.getJson('me'))! as Map<String, Object?>;
    return SpotifyUser(json['id']! as String, json['display_name'] as String?);
  }

  /// Eigene und gefolgte Playlists. Inhalte sind nur bei eigenen oder
  /// kollaborativen Playlists lesbar.
  Stream<RemotePlaylist> playlists(SpotifyUser me, {void Function(int total)? onTotal}) async* {
    await for (final item in _paged('me/playlists', onTotal: onTotal)) {
      final p = parsePlaylist(item, me.id);
      if (p != null) yield p;
    }
  }

  Stream<RemoteEntry<RemoteTrack>> playlistItems(String playlistId, {void Function(int)? onTotal}) async* {
    await for (final item in _paged('playlists/$playlistId/items', onTotal: onTotal)) {
      final entry = parseEntry(item);
      if (entry != null) yield entry;
    }
  }

  Stream<RemoteEntry<RemoteTrack>> savedTracks({void Function(int)? onTotal}) async* {
    await for (final item in _paged('me/tracks', onTotal: onTotal)) {
      final entry = parseEntry(item);
      if (entry != null) yield entry;
    }
  }

  Stream<RemoteEntry<RemoteAlbum>> savedAlbums({void Function(int)? onTotal}) async* {
    await for (final item in _paged('me/albums', onTotal: onTotal)) {
      final album = item['album'];
      if (album is Map) {
        yield RemoteEntry(parseAlbum(album.cast()), _date(item['added_at']));
      }
    }
  }

  Stream<RemoteArtist> followedArtists() async* {
    String? url = 'me/following';
    Map<String, String>? query = {'type': 'artist', 'limit': _pageSize};
    while (url != null) {
      final json = (await client.getJson(url, query: query))! as Map<String, Object?>;
      final page = (json['artists']! as Map).cast<String, Object?>();
      for (final a in (page['items'] as List? ?? const [])) {
        final artist = (a as Map).cast<String, Object?>();
        yield RemoteArtist(id: artist['id'] as String?, name: artist['name']! as String);
      }
      url = page['next'] as String?;
      query = null; // `next` enthält alle Parameter bereits
    }
  }

  /// Track-Suche. Im Development Mode liefert Spotify max. 10 Treffer.
  /// Feldfilter: `track:"…" artist:"…"` oder `isrc:…`.
  Future<List<RemoteTrack>> searchTracks(String query, {int limit = 10}) async {
    final json = (await client.getJson('search', query: {'q': query, 'type': 'track', 'limit': '$limit'}))
        as Map<String, Object?>?;
    final items = ((json?['tracks'] as Map?)?['items'] as List?) ?? const [];
    return [
      for (final item in items)
        if (item is Map) ?parseTrack(item.cast()),
    ];
  }

  /// Blättert durch eine Spotify-Liste (`items` + `next`).
  Stream<Map<String, Object?>> _paged(String path, {void Function(int)? onTotal}) async* {
    String? url = path;
    Map<String, String>? query = {'limit': _pageSize};
    var first = true;
    while (url != null) {
      final json = (await client.getJson(url, query: query))! as Map<String, Object?>;
      if (first) {
        onTotal?.call((json['total'] as num?)?.toInt() ?? 0);
        first = false;
      }
      for (final item in (json['items'] as List? ?? const [])) {
        if (item is Map) yield item.cast<String, Object?>();
      }
      url = json['next'] as String?;
      query = null;
    }
  }

  // ── Parser (statisch, damit sie ohne Netzwerk testbar sind) ──────────────

  static RemotePlaylist? parsePlaylist(Map<String, Object?> json, String meId) {
    final id = json['id'] as String?;
    if (id == null) return null;
    final owner = (json['owner'] as Map?)?.cast<String, Object?>();
    final ownerId = owner?['id'] as String?;
    final collaborative = json['collaborative'] == true;
    // Feld heißt seit 02/2026 `items`, vorher `tracks`.
    final counter = (json['items'] ?? json['tracks']) as Map?;
    return RemotePlaylist(
      service: SpotifyConfig.service,
      id: id,
      name: (json['name'] as String?) ?? '(ohne Namen)',
      description: _blankToNull(json['description'] as String?),
      ownerId: ownerId,
      ownerName: (owner?['display_name'] as String?) ?? ownerId,
      snapshot: json['snapshot_id'] as String?,
      readable: ownerId == meId || collaborative,
      trackCount: (counter?['total'] as num?)?.toInt(),
    );
  }

  /// Eintrag aus Playlist oder Likes. Lokale Dateien und Podcasts → `null`.
  static RemoteEntry<RemoteTrack>? parseEntry(Map<String, Object?> json) {
    // Feld heißt seit 02/2026 `item`, vorher `track`.
    final raw = json['item'] ?? json['track'];
    if (raw is! Map) return null;
    final track = parseTrack(raw.cast());
    if (track == null) return null;
    return RemoteEntry(track, _date(json['added_at']));
  }

  static RemoteTrack? parseTrack(Map<String, Object?> json) {
    final id = json['id'] as String?;
    if (id == null || json['is_local'] == true) return null;
    if ((json['type'] as String? ?? 'track') != 'track') return null;
    final artists = [
      for (final a in (json['artists'] as List? ?? const []))
        if (a is Map) RemoteArtist(id: a['id'] as String?, name: (a['name'] as String?) ?? '?'),
    ];
    final album = json['album'] is Map ? parseAlbum((json['album'] as Map).cast()) : null;
    final externalIds = (json['external_ids'] as Map?)?.cast<String, Object?>();
    return RemoteTrack(
      service: SpotifyConfig.service,
      id: id,
      title: (json['name'] as String?) ?? '(ohne Titel)',
      artists: artists,
      album: album,
      durationMs: (json['duration_ms'] as num?)?.toInt(),
      isrc: (externalIds?['isrc'] as String?)?.toUpperCase(),
      explicit: json['explicit'] == true,
      available: json['is_playable'] != false,
      rawJson: jsonEncode(json),
    );
  }

  static RemoteAlbum parseAlbum(Map<String, Object?> json) {
    final images = json['images'] as List?;
    return RemoteAlbum(
      id: json['id'] as String?,
      title: (json['name'] as String?) ?? '(ohne Titel)',
      artists: [
        for (final a in (json['artists'] as List? ?? const []))
          if (a is Map) RemoteArtist(id: a['id'] as String?, name: (a['name'] as String?) ?? '?'),
      ],
      releaseDate: json['release_date'] as String?,
      artworkUrl: images != null && images.isNotEmpty ? (images.first as Map)['url'] as String? : null,
    );
  }

  static DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value) : null;

  static String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s;
}
