import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/playlist_editor.dart';
import 'package:musichub/core/library/sort_key.dart';
import 'package:musichub/core/model/remote.dart';

void main() {
  group('keyBetween', () {
    test('liegt echt dazwischen, auch an den Rändern', () {
      for (final (a, b) in [
        (null, null),
        (null, 'a00000000'),
        ('a00000000', null),
        ('a00000000', 'a000000sg'),
        ('a00000000', 'a00000001'),
        ('a', 'b'),
        ('az', 'b'),
        ('1', '2'),
        (null, '1'),
        (null, '01'),
        ('zzz', null),
      ]) {
        final k = keyBetween(a, b);
        if (a != null) expect(k.compareTo(a), greaterThan(0), reason: '$a < $k');
        if (b != null) expect(k.compareTo(b), lessThan(0), reason: '$k < $b');
        expect(k.endsWith('0'), isFalse, reason: k);
      }
    });

    test('ungültige Reihenfolge wird abgelehnt', () {
      expect(() => keyBetween('b', 'a'), throwsArgumentError);
      expect(() => keyBetween('a', 'a'), throwsArgumentError);
      expect(() => keyBetween('A', null), throwsArgumentError);
    });

    test('2000 zufällige Einfügungen bleiben sortiert und kurz', () {
      final random = Random(42);
      final keys = [for (var i = 0; i < 20; i++) sortKeyForIndex(i)];
      for (var i = 0; i < 2000; i++) {
        final pos = random.nextInt(keys.length + 1);
        final k = keyBetween(pos == 0 ? null : keys[pos - 1], pos == keys.length ? null : keys[pos]);
        keys.insert(pos, k);
      }
      final sorted = [...keys]..sort();
      expect(keys, sorted);
      expect(keys.toSet().length, keys.length);
    });

    test('immer an dieselbe Stelle: Länge wächst langsam', () {
      String? lo = 'a00000000';
      const hi = 'a00000100';
      for (var i = 0; i < 500; i++) {
        lo = keyBetween(lo, hi);
      }
      expect(lo!.length, lessThan(120));
    });

    test('keysBetween: viele Schlüssel auf einmal, kurz und sortiert', () {
      final keys = keysBetween('a00000000', null, 1000);
      expect(keys, [...keys]..sort());
      expect(keys.first.compareTo('a00000000'), greaterThan(0));
      expect(keys.map((k) => k.length).reduce(max), lessThan(12));
    });
  });

  group('PlaylistEditor', () {
    late AppDatabase db;
    late PlaylistEditor editor;
    late LibraryQuery query;
    late List<String> tracks;

    setUp(() {
      db = AppDatabase.inMemory();
      editor = PlaylistEditor(db);
      query = LibraryQuery(db);
      final w = LibraryWriter(db);
      tracks = [
        for (final t in ['A', 'B', 'C', 'D'])
          w.upsertTrack(RemoteTrack(service: 'tidal', id: t, title: t, artists: const [RemoteArtist(name: 'X')])),
      ];
    });
    tearDown(() => db.close());

    List<String> titles(String playlistId) => query.tracks(playlistId: playlistId).map((r) => r.title).toList();

    test('anlegen, Songs anhängen, entfernen, umbenennen, löschen', () {
      final p = editor.create('  Roadtrip ');
      expect(query.playlists().single.name, 'Roadtrip');
      expect(query.playlists().single.editable, isTrue);

      editor.addTracks(p, [tracks[0], tracks[1]]);
      editor.addTracks(p, [tracks[2], tracks[0]]); // doppelt erlaubt
      expect(titles(p), ['A', 'B', 'C', 'A']);

      final rows = query.tracks(playlistId: p);
      editor.removeItems(p, [rows[3].itemId!]);
      expect(titles(p), ['A', 'B', 'C']);

      editor.rename(p, 'Sommer');
      expect(query.playlists().single.name, 'Sommer');
      expect(() => editor.rename(p, '   '), throwsArgumentError);

      editor.delete(p);
      expect(query.playlists(), isEmpty);
      expect(query.trackCount(), 4, reason: 'Songs bleiben in der Bibliothek');
    });

    test('verschieben ändert nur einen Eintrag', () {
      final p = editor.create('Mix');
      editor.addTracks(p, tracks);
      final rows = query.tracks(playlistId: p);
      final before = db.raw.select('SELECT id, sort_key FROM playlist_item').map((r) => '${r['id']}${r['sort_key']}').toSet();

      editor.move(p, rows[3].itemId!, 0); // D nach vorn
      expect(titles(p), ['D', 'A', 'B', 'C']);
      final after = db.raw.select('SELECT id, sort_key FROM playlist_item').map((r) => '${r['id']}${r['sort_key']}').toSet();
      expect(before.difference(after), hasLength(1));

      editor.move(p, rows[3].itemId!, 3); // wieder ans Ende
      expect(titles(p), ['A', 'B', 'C', 'D']);
      editor.move(p, rows[0].itemId!, 2); // A zwischen C und D
      expect(titles(p), ['B', 'C', 'A', 'D']);
    });

    test('Ordner: anlegen, verschieben, löschen (Playlists bleiben)', () {
      final w = LibraryWriter(db);
      final own = editor.create('Sommer');
      final imported = w.upsertPlaylist(const RemotePlaylist(service: 'tidal', id: 'x', name: 'DnB')).id;
      final folder = editor.createFolder('Party');
      editor.moveToFolder(own, folder);
      editor.moveToFolder(imported, folder);
      expect(query.folders().single.name, 'Party');
      expect(query.playlists().map((p) => p.folderId), everyElement(folder));

      // Import fasst den Ordner nicht an.
      w.upsertPlaylist(const RemotePlaylist(service: 'tidal', id: 'x', name: 'DnB neu'));
      expect(query.playlists().firstWhere((p) => p.id == imported).folderId, folder);

      editor.renameFolder(folder, 'Feiern');
      expect(query.folders().single.name, 'Feiern');
      expect(() => editor.moveToFolder(own, 'gibt-es-nicht'), throwsArgumentError);

      editor.deleteFolder(folder);
      expect(query.folders(), isEmpty);
      expect(query.playlists(), hasLength(2));
      expect(query.playlists().map((p) => p.folderId), everyElement(isNull));
    });

    test('importierte Playlists sind schreibgeschützt, Kopie ist bearbeitbar', () {
      final w = LibraryWriter(db);
      final imported = w.upsertPlaylist(const RemotePlaylist(service: 'tidal', id: 'x', name: 'DnB')).id;
      w.replacePlaylistItems(imported, [for (final t in tracks.reversed) RemoteEntry(t)]);

      expect(editor.isEditable(imported), isFalse);
      expect(() => editor.addTracks(imported, [tracks[0]]), throwsStateError);
      expect(() => editor.delete(imported), throwsStateError);

      final copy = editor.copyAsOwn(imported, 'DnB (eigene)');
      expect(titles(copy), ['D', 'C', 'B', 'A']);
      editor.addTracks(copy, [tracks[0]]);
      expect(titles(copy).last, 'A');
      expect(titles(imported), hasLength(4));
      expect(query.playlists().first.name, 'DnB (eigene)', reason: 'eigene Playlists zuerst');
    });
  });
}
