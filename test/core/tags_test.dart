import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/tags.dart';
import 'package:musichub/core/model/remote.dart';

void main() {
  late AppDatabase db;
  late TagEditor tags;
  late LibraryQuery q;
  late List<String> tracks;

  setUp(() {
    db = AppDatabase.inMemory();
    tags = TagEditor(db);
    q = LibraryQuery(db);
    final w = LibraryWriter(db);
    tracks = [
      for (final t in ['A', 'B', 'C'])
        w.upsertTrack(RemoteTrack(service: 'tidal', id: t, title: t, artists: const [RemoteArtist(name: 'X')])),
    ];
  });
  tearDown(() => db.close());

  test('anlegen (ohne Doppelte), vergeben, filtern, entfernen', () {
    final workout = tags.create(' Workout ');
    expect(tags.create('workout'), workout, reason: 'gleicher Name → gleicher Tag');
    final chill = tags.create('Chillig');
    expect(tags.tags().map((t) => t.name), ['Chillig', 'Workout']);
    expect(tags.tags().map((t) => t.color).toSet(), hasLength(2));

    expect(tags.tag(workout, [tracks[0], tracks[1]]), 2);
    expect(tags.tag(workout, [tracks[1], tracks[2]]), 1, reason: 'B hatte ihn schon');
    tags.tag(chill, [tracks[0]]);

    expect(q.tracks(tagId: workout).map((r) => r.title), ['A', 'B', 'C']);
    expect(q.tracks(tagId: chill).map((r) => r.title), ['A']);
    expect(q.tracks().first.tagIds, {workout, chill});
    expect(tags.tagsOf(tracks[0]), {workout, chill});

    tags.untag(workout, [tracks[1]]);
    expect(q.tracks(tagId: workout).map((r) => r.title), ['A', 'C']);
    tags.tag(workout, [tracks[1]]);
    expect(q.tracks(tagId: workout), hasLength(3), reason: 'wieder vergeben');
    expect(tags.tags().firstWhere((t) => t.id == workout).trackCount, 3);
  });

  test('umbenennen, löschen und rückgängig', () {
    final t = tags.create('Party');
    tags.tag(t, tracks);
    tags.rename(t, 'Feier');
    expect(tags.tags().single.name, 'Feier');

    tags.delete(t);
    expect(tags.tags(), isEmpty);
    expect(q.tracks().every((r) => r.tagIds.isEmpty), isTrue);

    expect(tags.undo.undoLast(), 'Tag gelöscht');
    expect(tags.tags().single.trackCount, 3);
    expect(q.tracks(tagId: t), hasLength(3));
  });
}
