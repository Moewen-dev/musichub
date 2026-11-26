import 'dart:convert';

import '../../core/model/remote.dart';
import '../../core/net/api_client.dart';
import '../../core/net/oauth.dart';

/// Feste Werte der Tidal-Anbindung (OpenAPI v2, Stand Spezifikation 1.10).
abstract final class TidalConfig {
  static const service = 'tidal';
  static final apiBase = Uri.parse('https://openapi.tidal.com/v2/');
  static final authorize = Uri.parse('https://login.tidal.com/authorize');
  static final token = Uri.parse('https://auth.tidal.com/v1/oauth2/token');

  /// Muss so im Tidal-Developer-Portal eingetragen sein.
  static final redirectUri = Uri.parse('http://127.0.0.1:43822/callback');

  static const scopes = [
    'user.read',
    'collection.read',
    'collection.write',
    'playlists.read',
    'playlists.write',
    'search.read',
  ];

  /// JSON:API-Medientyp laut Spezifikation.
  static const headers = {'Accept': 'application/vnd.api+json'};

  /// Maximale Anzahl IDs pro `filter[id]`.
  static const batchSize = 20;

  static OAuthConfig oauth(String clientId) => OAuthConfig(
        authorizeEndpoint: authorize,
        tokenEndpoint: token,
        clientId: clientId,
        redirectUri: redirectUri,
        scopes: scopes,
      );

  /// Format der Tidal-Client-IDs ist nicht dokumentiert → nur Plausibilität.
  static bool isValidClientId(String value) => RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(value.trim());
}

class TidalUser {
  const TidalUser(this.id, this.username, this.country);
  final String id;
  final String? username;

  /// Land des Kontos, für `countryCode` (Katalog-Verfügbarkeit).
  final String country;
}

/// Ein Eintrag einer Beziehungs-Liste (`data` mit `meta.addedAt`).
class TidalRef {
  const TidalRef(this.type, this.id, this.addedAt, {this.itemId});
  final String type;
  final String id;
  final DateTime? addedAt;

  /// Eintrags-ID in einer Playlist (zum Entfernen und Verschieben).
  final String? itemId;
}

/// Zugriff auf die Tidal-API (JSON:API): lesen und, für den Sync (M6),
/// Playlists und Favoriten schreiben.
class TidalApi {
  TidalApi(this.client);

  final ApiClient client;

  Future<TidalUser> me() async {
    final doc = _JsonApiDoc.parse(await client.getJson('users/me'));
    final user = doc.single!;
    final attrs = user.attributes;
    return TidalUser(user.id, attrs['username'] as String?, (attrs['country'] as String?) ?? 'DE');
  }

  // ── Listen von Referenzen ────────────────────────────────────────────────

  Stream<TidalRef> favoriteTracks() => _refs('userCollectionTracks/me/relationships/items');
  Stream<TidalRef> favoriteAlbums() => _refs('userCollectionAlbums/me/relationships/items');
  Stream<TidalRef> favoriteArtists() => _refs('userCollectionArtists/me/relationships/items');

  Stream<TidalRef> playlistItems(String playlistId, TidalUser me) =>
      _refs('playlists/$playlistId/relationships/items', {'countryCode': me.country});

  /// Eigene Playlists (Besitzer = angemeldeter Nutzer).
  Stream<RemotePlaylist> ownPlaylists(TidalUser me) async* {
    await for (final doc in _pages('playlists', {'filter[owners.id]': 'me', 'countryCode': me.country})) {
      for (final r in doc.list) {
        yield parsePlaylist(r, ownerName: me.username, own: true);
      }
    }
  }

  /// Playlists in „Meine Sammlung“ (auch fremde, gefolgte).
  Stream<RemotePlaylist> collectionPlaylists(TidalUser me) async* {
    await for (final doc in _pages('userCollectionPlaylists/me/relationships/items', {'include': 'items'})) {
      for (final ref in doc.list) {
        final r = doc.included[(ref.type, ref.id)];
        if (r != null && r.type == 'playlists') yield parsePlaylist(r, own: false);
      }
    }
  }

  // ── Details in Paketen (max. 20 IDs) ─────────────────────────────────────

  Future<List<RemoteTrack>> tracks(List<String> ids, TidalUser me) async {
    final result = <RemoteTrack>[];
    for (final chunk in _chunks(ids)) {
      final doc = _JsonApiDoc.parse(await client.getJson('tracks', query: {
        'filter[id]': chunk,
        'include': ['artists', 'albums'],
        'countryCode': me.country,
      }));
      await _completeIncluded(doc, me);
      for (final r in doc.list) {
        if (r.type == 'tracks') result.add(parseTrack(r, doc.included));
      }
    }
    return result;
  }

  /// Tidal lässt in `included` gelegentlich verknüpfte Künstler/Alben weg
  /// (beobachtet bei Features). Fehlende werden einzeln nachgeladen, sonst
  /// hieße der Künstler „?“.
  Future<void> _completeIncluded(_JsonApiDoc doc, TidalUser me) async {
    for (final type in const ['artists', 'albums']) {
      final missing = <String>{
        for (final r in doc.list)
          for (final ref in r.related(type))
            if (!doc.included.containsKey((type, ref.id))) ref.id,
      }.toList();
      for (final chunk in _chunks(missing)) {
        final extra = _JsonApiDoc.parse(await client.getJson(type, query: {
          'filter[id]': chunk,
          if (type == 'albums') 'include': ['artists'],
          'countryCode': me.country,
        }));
        for (final r in [...extra.list, ...extra.included.values]) {
          doc.included.putIfAbsent((r.type, r.id), () => r);
        }
      }
    }
  }

  Future<List<RemoteAlbum>> albums(List<String> ids, TidalUser me) async {
    final result = <RemoteAlbum>[];
    for (final chunk in _chunks(ids)) {
      final doc = _JsonApiDoc.parse(await client.getJson('albums', query: {
        'filter[id]': chunk,
        'include': ['artists'],
        'countryCode': me.country,
      }));
      for (final r in doc.list) {
        if (r.type == 'albums') result.add(parseAlbum(r, doc.included));
      }
    }
    return result;
  }

  Future<List<RemoteArtist>> artists(List<String> ids, TidalUser me) async {
    final result = <RemoteArtist>[];
    for (final chunk in _chunks(ids)) {
      final doc = _JsonApiDoc.parse(await client.getJson('artists', query: {
        'filter[id]': chunk,
        'countryCode': me.country,
      }));
      for (final r in doc.list) {
        if (r.type == 'artists') result.add(RemoteArtist(id: r.id, name: (r.attributes['name'] as String?) ?? '?'));
      }
    }
    return result;
  }

  // ── Suche ────────────────────────────────────────────────────────────────

  /// Tracks mit dieser ISRC (Details inkl. Künstler und Album).
  Future<List<RemoteTrack>> tracksByIsrc(String isrc, TidalUser me) async {
    final doc = _JsonApiDoc.parse(await client.getJson('tracks', query: {
      'filter[isrc]': [isrc],
      'include': ['artists', 'albums'],
      'countryCode': me.country,
    }));
    await _completeIncluded(doc, me);
    return [
      for (final r in doc.list)
        if (r.type == 'tracks') parseTrack(r, doc.included),
    ];
  }

  /// Freie Track-Suche. Die Suche liefert nur IDs, Details werden in einem
  /// zweiten Aufruf geladen.
  Future<List<RemoteTrack>> searchTracks(String query, TidalUser me, {int limit = 10}) async {
    final doc = _JsonApiDoc.parse(await client.getJson(
      'searchResults/${Uri.encodeComponent(query)}/relationships/tracks',
      query: {'countryCode': me.country, 'explicitFilter': 'INCLUDE'},
    ));
    final ids = [
      for (final r in doc.list)
        if (r.type == 'tracks') r.id,
    ].take(limit).toList();
    if (ids.isEmpty) return const [];
    final byId = {for (final t in await tracks(ids, me)) t.id: t};
    return [for (final id in ids) ?byId[id]]; // Reihenfolge der Suche behalten
  }

  // ── Schreiben (M6) ───────────────────────────────────────────────────────

  static const _write = {'Content-Type': 'application/vnd.api+json'};

  /// Maximale Einträge pro Hinzufügen/Entfernen bzw. Verschieben.
  static const writeBatch = 50;
  static const moveBatch = 20;

  /// Legt eine (nicht öffentliche) Playlist an und gibt ihre ID zurück.
  Future<String> createPlaylist(String name) async {
    final res = await client.send('POST', 'playlists', headers: _write, jsonBody: {
      'data': {
        'type': 'playlists',
        'attributes': {'name': _limit(name), 'accessType': 'UNLISTED'},
      },
    });
    return _JsonApiDoc.parse(res.json).single!.id;
  }

  Future<void> renamePlaylist(String playlistId, String name) => client.send('PATCH', 'playlists/$playlistId',
      headers: _write,
      jsonBody: {
        'data': {
          'type': 'playlists',
          'id': playlistId,
          'attributes': {'name': _limit(name)},
        },
      });

  /// Fügt Tracks in dieser Reihenfolge ein, vor [beforeItemId] oder am Ende.
  Future<void> addPlaylistItems(String playlistId, List<String> trackIds, {String? beforeItemId}) async {
    for (var i = 0; i < trackIds.length; i += writeBatch) {
      final chunk = trackIds.sublist(i, (i + writeBatch).clamp(0, trackIds.length));
      await client.send('POST', 'playlists/$playlistId/relationships/items', headers: _write, jsonBody: {
        'data': [for (final id in chunk) {'type': 'tracks', 'id': id}],
        'meta': {'onDuplicates': 'ADD', 'positionBefore': ?beforeItemId},
      });
    }
  }

  /// Entfernt Einträge (Track-ID und Eintrags-ID).
  Future<void> removePlaylistItems(String playlistId, List<TidalRef> items) async {
    for (var i = 0; i < items.length; i += writeBatch) {
      final chunk = items.sublist(i, (i + writeBatch).clamp(0, items.length));
      await client.send('DELETE', 'playlists/$playlistId/relationships/items', headers: _write, jsonBody: {
        'data': [for (final r in chunk) _itemRef(r)],
      });
    }
  }

  /// Verschiebt Einträge (in dieser Reihenfolge) vor [beforeItemId].
  Future<void> movePlaylistItems(String playlistId, List<TidalRef> items, {required String beforeItemId}) async {
    // Von hinten nach vorn: jedes Paket landet vor dem bereits verschobenen.
    var anchor = beforeItemId;
    for (var end = items.length; end > 0; end -= moveBatch) {
      final chunk = items.sublist((end - moveBatch).clamp(0, end), end);
      await client.send('PATCH', 'playlists/$playlistId/relationships/items', headers: _write, jsonBody: {
        'data': [for (final r in chunk) _itemRef(r)],
        'meta': {'positionBefore': anchor},
      });
      anchor = chunk.first.itemId!;
    }
  }

  /// Fügt Favoriten hinzu (älteste zuerst übergeben). Tidal übernimmt
  /// `addedAt` laut Spezifikation.
  Future<void> addFavoriteTracks(List<RemoteEntry<String>> tracks) async {
    for (var i = 0; i < tracks.length; i += writeBatch) {
      final chunk = tracks.sublist(i, (i + writeBatch).clamp(0, tracks.length));
      await client.send('POST', 'userCollectionTracks/me/relationships/items', headers: _write, jsonBody: {
        'data': [
          for (final e in chunk)
            {
              'type': 'tracks',
              'id': e.item,
              if (e.addedAt != null) 'meta': {'addedAt': e.addedAt!.toUtc().toIso8601String()},
            },
        ],
      });
    }
  }

  static Map<String, Object> _itemRef(TidalRef r) {
    final itemId = r.itemId;
    if (itemId == null) throw ArgumentError('Eintrag ${r.id} ohne itemId');
    return {'type': r.type, 'id': r.id, 'meta': {'itemId': itemId}};
  }

  static String _limit(String name) {
    final clean = name.trim();
    return clean.length > 250 ? clean.substring(0, 250) : clean;
  }

  // ── Paginierung ──────────────────────────────────────────────────────────

  Stream<TidalRef> _refs(String path, [Map<String, Object> query = const {}]) async* {
    await for (final doc in _pages(path, query)) {
      for (final r in doc.list) {
        yield TidalRef(r.type, r.id, _date(r.meta['addedAt']), itemId: r.meta['itemId'] as String?);
      }
    }
  }

  Stream<_JsonApiDoc> _pages(String path, Map<String, Object> query) async* {
    String? next = path;
    Map<String, Object>? q = query;
    while (next != null) {
      final doc = _JsonApiDoc.parse(await client.getJson(next, query: q));
      yield doc;
      next = relativeNext(doc.next);
      q = null; // Cursor-Link enthält bereits alle Parameter
    }
  }

  /// `links.next` ist relativ zur API-Basis und beginnt mit `/`
  /// (z. B. `/playlists?page[cursor]=…`).
  static String? relativeNext(String? next) {
    if (next == null || next.isEmpty) return null;
    if (next.startsWith('http')) return next;
    var path = next.startsWith('/') ? next.substring(1) : next;
    if (path.startsWith('v2/')) path = path.substring(3);
    return path;
  }

  static Iterable<List<String>> _chunks(List<String> ids) sync* {
    for (var i = 0; i < ids.length; i += TidalConfig.batchSize) {
      yield ids.sublist(i, (i + TidalConfig.batchSize).clamp(0, ids.length));
    }
  }

  // ── Parser ───────────────────────────────────────────────────────────────

  static RemotePlaylist parsePlaylist(JsonApiResource r, {String? ownerName, required bool own}) {
    final a = r.attributes;
    return RemotePlaylist(
      service: TidalConfig.service,
      id: r.id,
      name: (a['name'] as String?) ?? '(ohne Namen)',
      description: (a['description'] as String?)?.trim().isEmpty ?? true ? null : a['description'] as String,
      ownerName: own ? ownerName : (a['playlistType'] == 'EDITORIAL' ? 'TIDAL' : null),
      snapshot: a['lastModifiedAt'] as String?,
      trackCount: (a['numberOfItems'] as num?)?.toInt(),
      generated: isGenerated(a),
    );
  }

  /// Radios und Mixe: Typ `MIX`. Zur Sicherheit auch an der Beschreibung
  /// „Artist Radio“ erkannt (so von Tidal vergeben).
  static bool isGenerated(Map<String, Object?> attributes) =>
      attributes['playlistType'] == 'MIX' || attributes['description'] == 'Artist Radio';

  static RemoteTrack parseTrack(JsonApiResource r, Map<(String, String), JsonApiResource> included) {
    final a = r.attributes;
    final artists = [
      for (final ref in r.related('artists'))
        RemoteArtist(id: ref.id, name: (included[('artists', ref.id)]?.attributes['name'] as String?) ?? '?'),
    ];
    final albumRef = r.related('albums').firstOrNull;
    final album = albumRef == null ? null : included[('albums', albumRef.id)];
    return RemoteTrack(
      service: TidalConfig.service,
      id: r.id,
      title: (a['title'] as String?) ?? '(ohne Titel)',
      version: a['version'] as String?,
      artists: artists,
      album: album == null ? null : parseAlbum(album, included, fallbackArtists: artists.take(1).toList()),
      durationMs: parseIsoDuration(a['duration'] as String?),
      isrc: (a['isrc'] as String?)?.toUpperCase(),
      explicit: a['explicit'] == true,
      available: _isAvailable(a['availability']),
      rawJson: jsonEncode(r.raw),
    );
  }

  static RemoteAlbum parseAlbum(
    JsonApiResource r,
    Map<(String, String), JsonApiResource> included, {
    List<RemoteArtist> fallbackArtists = const [],
  }) {
    final refs = r.related('artists');
    final artists = refs.isEmpty
        ? fallbackArtists
        : [
            for (final ref in refs)
              RemoteArtist(id: ref.id, name: (included[('artists', ref.id)]?.attributes['name'] as String?) ?? '?'),
          ];
    return RemoteAlbum(
      id: r.id,
      title: (r.attributes['title'] as String?) ?? '(ohne Titel)',
      artists: artists,
      releaseDate: r.attributes['releaseDate'] as String?,
    );
  }

  /// `PT3M20S` / `PT1H2M3.5S` → Millisekunden.
  static int? parseIsoDuration(String? value) {
    if (value == null) return null;
    final m = RegExp(r'^P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?$').firstMatch(value);
    if (m == null) return null;
    final days = int.tryParse(m[1] ?? '') ?? 0;
    final hours = int.tryParse(m[2] ?? '') ?? 0;
    final minutes = int.tryParse(m[3] ?? '') ?? 0;
    final seconds = double.tryParse(m[4] ?? '') ?? 0;
    return ((((days * 24 + hours) * 60 + minutes) * 60 + seconds) * 1000).round();
  }

  static bool _isAvailable(Object? availability) =>
      availability is! List || availability.isEmpty || availability.contains('STREAM');

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}

/// Ein JSON:API-Ressourcenobjekt.
class JsonApiResource {
  JsonApiResource(this.raw);

  final Map<String, Object?> raw;

  String get id => raw['id']! as String;
  String get type => raw['type']! as String;
  Map<String, Object?> get attributes => ((raw['attributes'] as Map?) ?? const {}).cast();
  Map<String, Object?> get meta => ((raw['meta'] as Map?) ?? const {}).cast();

  /// Verknüpfte Ressourcen einer Beziehung (nur IDs).
  List<JsonApiResource> related(String relationship) {
    final rel = (raw['relationships'] as Map?)?[relationship];
    final data = rel is Map ? rel['data'] : null;
    if (data is List) {
      return [for (final d in data) if (d is Map) JsonApiResource(d.cast())];
    }
    if (data is Map) return [JsonApiResource(data.cast())];
    return const [];
  }
}

class _JsonApiDoc {
  _JsonApiDoc(this.list, this.single, this.included, this.next);

  factory _JsonApiDoc.parse(Object? json) {
    final doc = (json as Map?)?.cast<String, Object?>() ?? const {};
    final data = doc['data'];
    final list = <JsonApiResource>[];
    JsonApiResource? single;
    if (data is List) {
      for (final d in data) {
        if (d is Map) list.add(JsonApiResource(d.cast()));
      }
    } else if (data is Map) {
      single = JsonApiResource(data.cast());
    }
    final included = <(String, String), JsonApiResource>{};
    for (final i in (doc['included'] as List? ?? const [])) {
      if (i is Map) {
        final r = JsonApiResource(i.cast());
        included[(r.type, r.id)] = r;
      }
    }
    final links = (doc['links'] as Map?)?.cast<String, Object?>();
    return _JsonApiDoc(list, single, included, links?['next'] as String?);
  }

  final List<JsonApiResource> list;
  final JsonApiResource? single;
  final Map<(String, String), JsonApiResource> included;
  final String? next;
}
