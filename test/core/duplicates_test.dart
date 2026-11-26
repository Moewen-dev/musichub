import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/library/duplicates.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/playlist_editor.dart';
import 'package:musichub/core/matching/match_store.dart';
import 'package:musichub/core/model/remote.dart';

RemoteTrack track(String service, String id, String title, String artist, {int? sec = 200, String? isrc}) => RemoteTrack(
      service: service,
      id: id,
      title: title,
      artists: [RemoteArtist(name: artist)],
      durationMs: sec == null ? null : sec * 1000,
      isrc: isrc,
    );

void main() {
  late AppDatabase db;
  late LibraryWriter w;
  late LibraryQuery q;
  late DuplicateFinder finder;

  setUp(() {
    db = AppDatabase.inMemory();
    w = LibraryWriter(db);
    q = LibraryQuery(db);
    finder = DuplicateFinder(db);
  });
  tearDown(() => db.close());

  group('Rückgängig', () {
    test('Playlist-Bearbeitungen lassen sich Schritt für Schritt umkehren', () {
      final editor = PlaylistEditor(db);
      final a = w.upsertTrack(track('tidal', '1', 'A', 'X'));
      final b = w.upsertTrack(track('tidal', '2', 'B', 'X'));
      final p = editor.create('Mix');
      editor.addTracks(p, [a, b]);
      final items = q.tracks(playlistId: p);
      editor.move(p, items[1].itemId!, 0);
      editor.removeItems(p, [items[0].itemId!]);
      expect(q.tracks(playlistId: p).map((r) => r.title), ['B']);

      expect(editor.undo.undoLast(), 'Song entfernt');
      expect(q.tracks(playlistId: p).map((r) => r.title), ['B', 'A']);
      expect(editor.undo.undoLast(), 'Song verschoben');
      expect(q.tracks(playlistId: p).map((r) => r.title), ['A', 'B']);
      expect(editor.undo.undoLast(), '2 Songs hinzugefügt');
      expect(q.tracks(playlistId: p), isEmpty);
      expect(editor.undo.undoLast(), 'Playlist „Mix“ angelegt');
      expect(q.playlists(), isEmpty);
      expect(editor.undo.undoLast(), isNull);
    });

    test('Löschen einer Playlist und eines Ordners umkehrbar', () {
      final editor = PlaylistEditor(db);
      final p = editor.create('Mix');
      final f = editor.createFolder('Party');
      editor.moveToFolder(p, f);
      editor.deleteFolder(f);
      editor.delete(p);
      expect(q.playlists(), isEmpty);
      editor.undo.undoLast();
      editor.undo.undoLast();
      expect(q.playlists().single.folderId, f);
      expect(q.folders().single.name, 'Party');
    });

    test('es werden höchstens 50 Schritte aufgehoben', () {
      final editor = PlaylistEditor(db);
      final p = editor.create('Mix');
      for (var i = 0; i < 60; i++) {
        editor.rename(p, 'Mix $i');
      }
      expect(db.raw.select('SELECT count(*) n FROM undo_log').first['n'], 50);
    });
  });

  group('Duplikate', () {
    test('findet gleiche Songs aus zwei Diensten, nicht aber Live-Fassungen', () {
      w.upsertTrack(track('spotify', 's1', 'Halo', 'Beyoncé', sec: null));
      w.upsertTrack(track('tidal', 't1', 'Halo', 'Beyonce', sec: 261));
      w.upsertTrack(track('tidal', 't2', 'Halo - Live', 'Beyoncé', sec: 262));
      w.upsertTrack(track('tidal', 't3', 'Sweet Dreams', 'Beyoncé'));
      final pairs = finder.find();
      expect(pairs, hasLength(1));
      final titles = q.tracks().where((r) => {pairs.single.a, pairs.single.b}.contains(r.trackId)).map((r) => r.title);
      expect(titles.toSet(), {'Halo'});
    });

    test('findet Duplikate über Zuordnungen aus dem Abgleich', () {
      final s = w.upsertTrack(track('spotify', 's1', 'Ganz anders', 'X'));
      final t = w.upsertTrack(track('tidal', 't1', 'Völlig verschieden', 'Y'));
      MatchStore(db).confirm(s, 'tidal', 't1');
      final pair = finder.find().single;
      expect({pair.a, pair.b}, {s, t});
      expect(pair.reason, 'Zuordnung beim Abgleich');
    });

    test('„keine Duplikate“ blendet das Paar dauerhaft aus', () {
      w.upsertTrack(track('spotify', 's1', 'Halo', 'Beyoncé'));
      w.upsertTrack(track('tidal', 't1', 'Halo', 'Beyoncé'));
      final pair = finder.find().single;
      finder.dismiss(pair.b, pair.a);
      expect(finder.find(), isEmpty);
      finder.undo.undoLast();
      expect(finder.find(), hasLength(1));
    });

    test('Zusammenführen übernimmt Dienste, Playlists, Likes – und ist umkehrbar', () {
      final s = w.upsertTrack(track('spotify', 's1', 'Halo', 'Beyoncé', sec: null));
      final t = w.upsertTrack(track('tidal', 't1', 'Halo', 'Beyoncé', sec: 261, isrc: 'USSM10804554'));
      w.markSaved('spotify', 'track', s, DateTime(2015));
      w.markSaved('tidal', 'track', t, DateTime(2024));
      final pl = w.upsertPlaylist(const RemotePlaylist(service: 'spotify', id: 'p', name: 'Liebe')).id;
      w.replacePlaylistItems(pl, [RemoteEntry(s)]);
      MatchStore(db).confirm(s, 'tidal', 't1');

      expect(finder.preferredKeep(s, t), s, reason: 'gleich viele Dienste → älterer Song');
      finder.merge(s, t);

      expect(q.trackCount(), 1);
      final row = q.tracks().single;
      expect(row.trackId, s);
      expect(row.services, {'spotify', 'tidal'});
      expect(row.isrc, 'USSM10804554');
      expect(row.durationMs, 261000);
      expect(q.likedCount('spotify') + q.likedCount('tidal'), 2);
      expect(q.tracks(playlistId: pl).single.trackId, s);
      final store = MatchStore(db);
      expect(store.resolve(s, 'tidal'), 't1');
      expect(db.raw.select('SELECT count(*) n FROM match WHERE deleted_at IS NULL').first['n'], 0,
          reason: 'Zuordnung auf eigenen Dienst-Track ist überflüssig');
      expect(finder.find(), isEmpty);

      expect(finder.undo.undoLast(), 'Songs zusammengeführt');
      expect(q.trackCount(), 2);
      expect(q.tracks(search: 'halo').map((r) => r.services).toSet(), {
        {'spotify'},
        {'tidal'},
      });
      expect(store.resolve(s, 'tidal'), 't1', reason: 'Bestätigung wieder da');
      expect(q.tracks().firstWhere((r) => r.trackId == s).durationMs, isNull);
    });

    test('Suche im Hintergrund-Isolate liefert dasselbe', () async {
      w.upsertTrack(track('spotify', 's1', 'Halo', 'Beyoncé'));
      w.upsertTrack(track('tidal', 't1', 'Halo', 'Beyoncé'));
      final background = await finder.findInBackground();
      expect(background.map((p) => '${p.a}|${p.b}'), finder.find().map((p) => '${p.a}|${p.b}'));
      expect(background, hasLength(1));
    });

    test('Aufteilen trennt eine Dienst-Fassung samt Likes und Playlist-Einträgen ab', () {
      final s = w.upsertTrack(track('spotify', 's1', 'Halo', 'Beyoncé', sec: 261));
      final t = w.upsertTrack(track('tidal', 't1', 'Halo - Live', 'Beyoncé', sec: 300));
      w.markSaved('tidal', 'track', t, DateTime(2024));
      final tidalList = w.upsertPlaylist(const RemotePlaylist(service: 'tidal', id: 'p', name: 'Live')).id;
      w.replacePlaylistItems(tidalList, [RemoteEntry(t)]);
      final own = PlaylistEditor(db).create('Eigene');
      PlaylistEditor(db).addTracks(own, [t]);
      finder.merge(s, t); // versehentlich zusammengeführt
      expect(finder.versionsOf(s), hasLength(2));

      final split = finder.split(s, 'tidal', 't1');
      expect(q.trackCount(), 2);
      final newRow = q.tracks(ids: {split}).single;
      expect(newRow.title, 'Halo - Live');
      expect(newRow.services, {'tidal'});
      expect(newRow.durationMs, 300000);
      expect(q.tracks(ids: {s}).single.services, {'spotify'});
      expect(q.likedCount('tidal'), 1);
      expect(db.raw.select("SELECT entity_id FROM library_item WHERE service = 'tidal'").single['entity_id'], split);
      expect(q.tracks(playlistId: tidalList).single.trackId, split, reason: 'importierte Tidal-Playlist');
      expect(q.tracks(playlistId: own).single.trackId, s, reason: 'eigene Playlist bleibt beim Original');
      expect(finder.find(), isEmpty, reason: 'Paar gilt danach als „keine Duplikate“');
      expect(() => finder.split(s, 'spotify', 's1'), throwsStateError, reason: 'nur noch eine Fassung');

      expect(finder.undo.undoLast(), 'Song aufgeteilt');
      expect(q.trackCount(), 1);
      expect(q.tracks().single.services, {'spotify', 'tidal'});
      expect(q.tracks(playlistId: tidalList).single.trackId, s);
    });
  });
}
