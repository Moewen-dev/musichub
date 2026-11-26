import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/playlist_editor.dart';
import 'package:musichub/core/matching/match_store.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/core/sync/favorites_sync.dart';
import 'package:musichub/core/sync/playlist_sync.dart';
import 'package:musichub/core/sync/sync_diff.dart';
import 'package:musichub/core/sync/sync_remote.dart';
import 'package:musichub/core/sync/sync_store.dart';

import '../support/fake_remote.dart';

RemoteTrack track(String service, String id, String title) =>
    RemoteTrack(service: service, id: id, title: title, artists: const [RemoteArtist(name: 'X')], durationMs: 200000);

void main() {
  group('Drei-Wege-Vergleich', () {
    List<RemoteItem> items(List<String> ids) => [for (var i = 0; i < ids.length; i++) RemoteItem(ids[i], 'r$i')];

    test('nur Hub geändert → hinzufügen, entfernen, umsortieren', () {
      final remote = items(['a', 'b', 'c']);
      final d = diffPlaylist(hub: ['c', 'a', 'd'], remote: remote, snapshot: ['a', 'b', 'c']);
      expect(d.added, ['d']);
      expect(d.removed, ['b']);
      expect(d.external, isEmpty);
      expect(simulate(remote, d.ops), ['c', 'a', 'd']);
    });

    test('im Dienst hinzugefügt → externe Änderung, standardmäßig übernommen', () {
      final remote = items(['a', 'x', 'b']);
      final d = diffPlaylist(hub: ['a', 'b'], remote: remote, snapshot: ['a', 'b']);
      expect(d.external.single.trackId, 'x');
      expect(d.external.single.added, isTrue);
      expect(d.isEmpty, isTrue, reason: 'Dienst bleibt, wie er ist');
      expect(d.desired, ['a', 'x', 'b']);

      final discard = diffPlaylist(hub: ['a', 'b'], remote: remote, snapshot: ['a', 'b'], adoptExternal: (_) => false);
      expect(discard.removed, ['x']);
      expect(simulate(remote, discard.ops), ['a', 'b']);
    });

    test('im Dienst entfernt → externe Änderung', () {
      final d = diffPlaylist(hub: ['a', 'b'], remote: items(['a']), snapshot: ['a', 'b']);
      expect(d.external.single.delta, -1);
      expect(d.isEmpty, isTrue);
      final discard = diffPlaylist(hub: ['a', 'b'], remote: items(['a']), snapshot: ['a', 'b'], adoptExternal: (_) => false);
      expect(discard.added, ['b']);
    });

    test('abgebrochener Lauf: schon Hinzugefügtes gilt nicht als extern', () {
      final d = diffPlaylist(hub: ['a', 'b', 'c'], remote: items(['a', 'b']), snapshot: ['a']);
      expect(d.external, isEmpty);
      expect(d.added, ['c']);
    });

    test('Mehrfach-Einträge werden gezählt', () {
      final remote = items(['a', 'a', 'b']);
      final d = diffPlaylist(hub: ['a', 'b', 'a', 'a'], remote: remote, snapshot: ['a', 'a', 'b']);
      expect(d.added, ['a']);
      expect(d.removed, isEmpty);
      expect(simulate(remote, d.ops), ['a', 'b', 'a', 'a']);
    });

    test('„nur hinzufügen“ entfernt und sortiert nie', () {
      final remote = items(['b', 'x']);
      final d = diffPlaylist(hub: ['a', 'b'], remote: remote, snapshot: ['b', 'y'], mode: SyncMode.append);
      expect(d.removed, isEmpty);
      expect(d.added, ['a']);
      expect(simulate(remote, d.ops), ['b', 'x', 'a']);
    });

    test('zufällige Listen: Ergebnis ist immer der Hub', () {
      final rnd = Random(7);
      for (var round = 0; round < 500; round++) {
        List<String> random(int n) => [for (var i = 0; i < n; i++) 't${rnd.nextInt(8)}'];
        final hub = random(rnd.nextInt(12));
        final remote = items(random(rnd.nextInt(12)));
        final d = diffPlaylist(hub: hub, remote: remote, snapshot: [for (final i in remote) i.trackId]);
        expect(simulate(remote, d.ops), hub, reason: 'Hub $hub, Dienst ${remote.map((i) => i.trackId)}');
        for (final op in d.ops) {
          if (op is MoveOp) expect(op.items, isNotEmpty);
        }
      }
    });

    test('Umsortieren verschiebt nur, was nötig ist', () {
      final ids = [for (var i = 0; i < 100; i++) 't$i'];
      final remote = items(ids);
      final hub = [...ids]..insert(10, ids[50]);
      hub.removeAt(51);
      final d = diffPlaylist(hub: hub, remote: remote, snapshot: ids);
      expect(d.ops.whereType<MoveOp>().single.items.single.trackId, 't50');
      expect(d.added, isEmpty);
      expect(d.removed, isEmpty);
      expect(d.moved, 1);
    });
  });

  group('Playlist-Sync', () {
    late AppDatabase db;
    late LibraryWriter w;
    late PlaylistEditor editor;
    late SyncStore store;
    late FakeRemote tidal;
    late PlaylistSync sync;
    var backups = 0;

    setUp(() {
      db = AppDatabase.inMemory();
      w = LibraryWriter(db);
      editor = PlaylistEditor(db);
      store = SyncStore(db);
      tidal = FakeRemote();
      backups = 0;
      sync = PlaylistSync(db: db, remote: tidal, beforeSync: () => backups++);
    });
    tearDown(() => db.close());

    /// Spotify-Song mit bestätigter Tidal-Zuordnung.
    String song(String n, {bool inTidal = true}) {
      final id = w.upsertTrack(track('spotify', 's$n', 'Song $n'));
      if (inTidal) {
        w.rememberServiceTrack(track('tidal', 't$n', 'Song $n'));
        MatchStore(db).confirm(id, 'tidal', 't$n');
      }
      return id;
    }

    test('legt die Playlist an, überträgt und merkt sich den Stand', () async {
      final p = editor.create('Mix');
      editor.addTracks(p, [song('1'), song('2'), song('3', inTidal: false)]);
      final t = store.target(store.addTarget(p, 'tidal'))!;

      final preview = await sync.preview(t);
      expect(preview.createRemote, isTrue);
      expect(preview.diff.added, ['t1', 't2']);
      expect(preview.unresolved, hasLength(1));
      expect(preview.label('t1'), 'Song 1 – X');

      final result = await sync.run(t);
      expect(result.added, 2);
      expect(result.verified, isTrue);
      expect(backups, 1);
      final after = store.target(t.id)!;
      expect(tidal.names[after.remotePlaylistId], 'Mix');
      expect(tidal.ids(after.remotePlaylistId!), ['t1', 't2']);
      expect(after.snapshot, ['t1', 't2']);

      final run = store.runs().single;
      expect(run.status, 'ok');
      expect(run.unavailable.single, startsWith('Song 3'));
      expect(store.createdRemoteIds('tidal'), {after.remotePlaylistId});

      expect((await sync.preview(after)).hasChanges, isFalse, reason: 'zweiter Sync: nichts zu tun');
    });

    test('Änderungen im Hub werden nachgezogen, Änderungen in Tidal übernommen', () async {
      final p = editor.create('Mix');
      final a = song('1'), b = song('2'), c = song('3');
      editor.addTracks(p, [a, b]);
      final id = store.addTarget(p, 'tidal');
      await sync.run(store.target(id)!);
      final remoteId = store.target(id)!.remotePlaylistId!;

      // Hub: c dazu, a raus. Tidal: Song 4 vorne eingefügt.
      editor.addTracks(p, [c]);
      editor.removeItems(p, [LibraryQuery(db).tracks(playlistId: p).firstWhere((r) => r.trackId == a).itemId!]);
      tidal.catalog['t4'] = track('tidal', 't4', 'Song 4');
      tidal.externalAdd(remoteId, 't4', at: 0);

      final preview = await sync.preview(store.target(id)!);
      expect(preview.diff.external.single.trackId, 't4');
      expect(preview.label('t4'), 'Song 4 – X');
      final result = await sync.run(store.target(id)!);
      expect(result.adopted, 1);
      expect(tidal.ids(remoteId), ['t4', 't2', 't3']);
      expect(LibraryQuery(db).tracks(playlistId: p).map((r) => r.title), ['Song 4', 'Song 2', 'Song 3']);
      expect((await sync.preview(store.target(id)!)).hasChanges, isFalse);

      expect(editor.undo.undoLast(), 'Änderungen aus Tidal übernommen');
      expect(LibraryQuery(db).tracks(playlistId: p).map((r) => r.title), ['Song 2', 'Song 3']);
    });

    test('Abbruch mitten im Lauf: nächster Lauf vergleicht neu, ohne Doppelte', () async {
      final p = editor.create('Mix');
      editor.addTracks(p, [song('1'), song('2')]);
      final id = store.addTarget(p, 'tidal');
      await sync.run(store.target(id)!);
      final remoteId = store.target(id)!.remotePlaylistId!;

      final more = [for (var i = 3; i < 160; i++) song('$i')];
      editor.addTracks(p, more);
      editor.move(p, LibraryQuery(db).tracks(playlistId: p).last.itemId!, 0);
      tidal.failAfter = tidal.calls + 1; // erstes Paket klappt, zweites nicht
      await expectLater(sync.run(store.target(id)!), throwsStateError);
      expect(store.runs().first.status, 'failed');
      expect(store.target(id)!.snapshot, ['t1', 't2'], reason: 'Snapshot erst am Ende');

      tidal.failAfter = null;
      final preview = await sync.preview(store.target(id)!);
      expect(preview.diff.external, isEmpty);
      await sync.run(store.target(id)!);
      expect(tidal.ids(remoteId), ['t159', 't1', 't2', for (var i = 3; i < 159; i++) 't$i']);
      expect(store.target(id)!.remotePlaylistId, remoteId, reason: 'keine zweite Playlist');
      expect(tidal.playlists, hasLength(1));
    });

    test('importierte Playlist: externe Änderungen werden überschrieben', () async {
      final pl = w.upsertPlaylist(const RemotePlaylist(service: 'spotify', id: 'sp', name: 'Liebe')).id;
      w.replacePlaylistItems(pl, [RemoteEntry(song('1'))]);
      final id = store.addTarget(pl, 'tidal');
      await sync.run(store.target(id)!);
      final remoteId = store.target(id)!.remotePlaylistId!;
      tidal.externalAdd(remoteId, 't9');

      final preview = await sync.preview(store.target(id)!);
      expect(preview.hubEditable, isFalse);
      expect(preview.diff.removed, ['t9']);
      await sync.run(store.target(id)!);
      expect(tidal.ids(remoteId), ['t1']);
    });

    test('vorhandene Playlist verknüpfen braucht Bestätigung beim ersten Mal', () async {
      final remoteId = await tidal.createPlaylist('Alt');
      tidal.externalAdd(remoteId, 't7');
      final p = editor.create('Neu');
      editor.addTracks(p, [song('1')]);
      final t = store.target(store.addTarget(p, 'tidal', remotePlaylistId: remoteId))!;
      final preview = await sync.preview(t);
      expect(preview.firstLink, isTrue);
      expect(preview.diff.removed, ['t7']);
      expect(() => store.addTarget(editor.create('Andere'), 'tidal', remotePlaylistId: remoteId), throwsStateError);
      expect(() => store.addTarget(p, 'tidal'), throwsStateError);
    });

    test('nicht verfügbare Songs werden gemeldet, nicht übertragen', () async {
      final p = editor.create('Mix');
      final s = w.upsertTrack(track('spotify', 's1', 'Weg'));
      w.rememberServiceTrack(RemoteTrack(service: 'tidal', id: 't1', title: 'Weg', artists: const [], available: false));
      MatchStore(db).confirm(s, 'tidal', 't1');
      editor.addTracks(p, [s, song('2')]);
      final preview = await sync.preview(store.target(store.addTarget(p, 'tidal'))!);
      expect(preview.unavailable, [s]);
      expect(preview.diff.added, ['t2']);
    });
  });

  group('Lieblingssongs', () {
    test('überträgt chronologisch, nur Fehlende, und merkt sie sich', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final w = LibraryWriter(db);
      final tidal = FakeRemote();
      String liked(String n, DateTime at, {bool match = true}) {
        final id = w.upsertTrack(track('spotify', 's$n', 'Song $n'));
        w.markSaved('spotify', 'track', id, at);
        if (match) MatchStore(db).confirm(id, 'tidal', 't$n');
        return id;
      }

      liked('1', DateTime(2020));
      liked('2', DateTime(2015));
      liked('3', DateTime(2018), match: false);
      liked('4', DateTime(2019));
      tidal.favorites.add(const RemoteEntry('t4'));

      final fav = FavoritesSync(db: db, remote: tidal);
      final preview = await fav.preview();
      expect(preview.toAdd.map((c) => c.remoteTrackId), ['t2', 't1']);
      expect(preview.unresolved, hasLength(1));
      expect(await fav.run(preview), 2);
      expect(tidal.favorites.skip(1).map((e) => e.addedAt), [DateTime(2015), DateTime(2020)]);
      expect(LibraryQuery(db).likedCount('tidal'), 2);
      expect((await fav.preview()).toAdd, isEmpty);
    });
  });
}
