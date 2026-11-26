import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/tags.dart';
import 'package:musichub/core/model/remote.dart';

void main() {
  late AppDatabase db;
  late LibraryQuery q;

  setUp(() {
    db = AppDatabase.inMemory();
    q = LibraryQuery(db);
    final w = LibraryWriter(db);
    for (final (id, title, artist, album, sec, saved) in [
      ('1', 'Zebra', 'Beta', 'B-Album', 300, 2021),
      ('2', 'Apfel', 'Alpha', 'Z-Album', 100, 2019),
      ('3', 'Mitte', 'Alpha', 'A-Album', 200, 2023),
    ]) {
      final t = w.upsertTrack(RemoteTrack(
        service: 'tidal',
        id: id,
        title: title,
        artists: [RemoteArtist(name: artist)],
        album: RemoteAlbum(title: album),
        durationMs: sec * 1000,
      ));
      w.markSaved('tidal', 'track', t, DateTime(saved));
    }
  });
  tearDown(() => db.close());

  List<String> titles(List<String> ids) => [for (final r in PagedTracks(q, ids).let) r.title];

  test('Sortierungen der ID-Liste', () {
    expect(titles(q.trackIds()), ['Mitte', 'Apfel', 'Zebra'], reason: 'Künstler, dann Album');
    expect(titles(q.trackIds(sort: LibrarySort.title)), ['Apfel', 'Mitte', 'Zebra']);
    expect(titles(q.trackIds(sort: LibrarySort.title, ascending: false)), ['Zebra', 'Mitte', 'Apfel']);
    expect(titles(q.trackIds(sort: LibrarySort.album)), ['Mitte', 'Zebra', 'Apfel']);
    expect(titles(q.trackIds(sort: LibrarySort.duration)), ['Apfel', 'Mitte', 'Zebra']);
    expect(titles(q.trackIds(sort: LibrarySort.added, ascending: false)), ['Mitte', 'Zebra', 'Apfel']);
  });

  test('Suche und Tag-Filter', () {
    expect(titles(q.trackIds(search: 'alpha')), ['Mitte', 'Apfel']);
    final tags = TagEditor(db);
    final t = tags.create('Lang');
    tags.tag(t, [q.trackIds(sort: LibrarySort.title).last]);
    expect(titles(q.trackIds(tagId: t)), ['Zebra']);
  });

  test('Details werden seitenweise geladen', () {
    final ids = q.trackIds(sort: LibrarySort.title);
    final paged = PagedTracks(q, ids, pageSize: 2);
    expect(paged.length, 3);
    expect(paged.row(2).title, 'Zebra');
    expect(paged.row(0).artists, 'Alpha');
    // Inzwischen gelöschter Song → Platzhalter statt Absturz.
    db.raw.execute('UPDATE track SET deleted_at = 1');
    expect(PagedTracks(q, ids).row(1).title, '…');
  });
}

extension on PagedTracks {
  List<LibraryRow> get let => [for (var i = 0; i < length; i++) row(i)];
}
