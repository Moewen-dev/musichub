import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/sort_key.dart';
import 'package:musichub/core/model/remote.dart';

RemoteTrack spotifyTrack(
  String id,
  String title, {
  String artist = 'Daft Punk',
  String? artistId = 'ar-daft',
  String album = 'Discovery',
  String? albumId = 'al-disc',
  String? isrc,
  int? duration = 200000,
}) =>
    RemoteTrack(
      service: 'spotify',
      id: id,
      title: title,
      artists: [RemoteArtist(id: artistId, name: artist)],
      album: RemoteAlbum(id: albumId, title: album, artists: [RemoteArtist(id: artistId, name: artist)]),
      durationMs: duration,
      isrc: isrc,
    );

void main() {
  late AppDatabase db;
  late LibraryWriter writer;
  late LibraryQuery query;

  setUp(() {
    db = AppDatabase.inMemory();
    writer = LibraryWriter(db);
    query = LibraryQuery(db);
  });
  tearDown(() => db.close());

  test('Sortierschlüssel sind lexikografisch in Positionsreihenfolge', () {
    final keys = [for (var i = 0; i < 5000; i++) sortKeyForIndex(i)];
    expect([...keys]..sort(), keys);
  });

  test('gleicher Dienst-Track wird nicht doppelt angelegt', () {
    final a = writer.upsertTrack(spotifyTrack('t1', 'One More Time'));
    final b = writer.upsertTrack(spotifyTrack('t1', 'One More Time'));
    expect(a, b);
    expect(query.trackCount(), 1);
  });

  test('Künstler und Alben werden wiederverwendet', () {
    writer.upsertTrack(spotifyTrack('t1', 'One More Time'));
    writer.upsertTrack(spotifyTrack('t2', 'Aerodynamic'));
    expect(db.raw.select('SELECT COUNT(*) n FROM artist').first['n'], 1);
    expect(db.raw.select('SELECT COUNT(*) n FROM album').first['n'], 1);
  });

  test('gleiche ISRC aus anderem Dienst → derselbe Song + Match', () {
    final s = writer.upsertTrack(spotifyTrack('t1', 'One More Time', isrc: 'GBDUW0000059'));
    final t = writer.upsertTrack(const RemoteTrack(
      service: 'tidal',
      id: '99',
      title: 'One More Time',
      artists: [RemoteArtist(id: '5', name: 'Daft Punk')],
      isrc: 'GBDUW0000059',
    ));
    expect(t, s);
    final match = db.raw.select('SELECT * FROM match').single;
    expect(match['method'], 'isrc');
    expect(match['service'], 'tidal');
    expect(query.tracks().single.services, {'spotify', 'tidal'});
  });

  test('Datenexport (ohne IDs) und später API landen beim selben Song', () {
    // Datenexport: Spotify-Track-ID aus der URI, aber keine Künstler-/Album-IDs.
    final fromExport = writer.upsertTrack(spotifyTrack(
      't1', 'One More Time', artistId: null, albumId: null, duration: null,
    ));
    // API liefert später dieselbe Track-ID mit allen Details.
    final fromApi = writer.upsertTrack(spotifyTrack('t1', 'One More Time', isrc: 'GBDUW0000059'));
    expect(fromApi, fromExport);
    final row = query.tracks().single;
    expect(row.isrc, 'GBDUW0000059');
    expect(row.durationMs, 200000);
    expect(db.raw.select('SELECT COUNT(*) n FROM artist').first['n'], 1);
    expect(db.raw.select('SELECT COUNT(*) n FROM album').first['n'], 1);
  });

  test('Suche über Titel, Künstler und Album, ohne Akzente, mit Präfix', () {
    writer.upsertTrack(spotifyTrack('t1', 'One More Time'));
    writer.upsertTrack(spotifyTrack('t2', 'Déjà Vu', artist: 'Beyoncé', artistId: 'b', album: "B'Day", albumId: 'bd'));
    expect(query.tracks(search: 'beyon').map((r) => r.title), ['Déjà Vu']);
    expect(query.tracks(search: 'deja').map((r) => r.title), ['Déjà Vu']);
    expect(query.tracks(search: 'discov').map((r) => r.title), ['One More Time']);
    expect(query.tracks(search: 'daft time').map((r) => r.title), ['One More Time']);
    expect(query.tracks(search: '"; DROP TABLE track; --'), isEmpty);
  });

  test('Likes: Anzahl und „hinzugefügt am“', () {
    final id = writer.upsertTrack(spotifyTrack('t1', 'One More Time'));
    writer.markSaved('spotify', 'track', id, DateTime(2019, 5, 1));
    writer.markSaved('spotify', 'track', id, DateTime(2019, 5, 1)); // doppelt
    expect(query.likedCount('spotify'), 1);
    expect(query.tracks().single.addedAt, DateTime(2019, 5, 1));
  });

  test('Playlist: Snapshot steuert Neuladen, Einträge in Reihenfolge', () {
    const p = RemotePlaylist(service: 'spotify', id: 'pl1', name: 'Mix', snapshot: 's1');
    final first = writer.upsertPlaylist(p);
    expect(first.created, isTrue);
    expect(first.contentChanged, isTrue);

    final ids = [
      writer.upsertTrack(spotifyTrack('t1', 'A')),
      writer.upsertTrack(spotifyTrack('t2', 'B')),
    ];
    writer.replacePlaylistItems(first.id, [for (final i in ids) RemoteEntry(i)]);

    final same = writer.upsertPlaylist(p);
    expect(same.id, first.id);
    expect(same.contentChanged, isFalse);

    final changed = writer.upsertPlaylist(
      const RemotePlaylist(service: 'spotify', id: 'pl1', name: 'Mix (neu)', snapshot: 's2'),
    );
    expect(changed.contentChanged, isTrue);
    writer.replacePlaylistItems(changed.id, [RemoteEntry(ids[1]), RemoteEntry(ids[0])]);

    final pl = query.playlists().single;
    expect(pl.name, 'Mix (neu)');
    expect(pl.itemCount, 2);
    final order = db.raw.select(
      'SELECT t.title FROM playlist_item pi JOIN track t ON t.id = pi.track_id '
      'WHERE pi.playlist_id = ? AND pi.deleted_at IS NULL ORDER BY pi.sort_key',
      [pl.id],
    ).map((r) => r['title']);
    expect(order, ['B', 'A']);
  });

  test('Änderungen werden für den Geräte-Sync protokolliert', () {
    writer.upsertTrack(spotifyTrack('t1', 'One More Time'));
    final entities = db.raw
        .select('SELECT DISTINCT entity FROM change_log')
        .map((r) => r['entity'] as String)
        .toSet();
    expect(entities, containsAll(['track', 'artist', 'album']));
  });
}
