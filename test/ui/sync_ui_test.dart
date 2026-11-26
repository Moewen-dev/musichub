import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/playlist_editor.dart';
import 'package:musichub/core/matching/match_store.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/core/sync/sync_store.dart';
import 'package:musichub/ui/app.dart';

import '../support/fake_remote.dart';

void main() {
  late AppServices services;
  late FakeRemote tidal;

  setUp(() {
    services = AppServices.inMemory();
    tidal = FakeRemote();
    services.syncRemote = (_) => tidal;
  });
  tearDown(() => services.dispose());

  testWidgets('Vorschau zeigt Änderungen, Sync überträgt und protokolliert', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = services.database;
    final w = LibraryWriter(db);
    final editor = PlaylistEditor(db);
    final p = editor.create('Roadtrip');
    for (final n in ['1', '2']) {
      final id = w.upsertTrack(RemoteTrack(service: 'spotify', id: 's$n', title: 'Song $n', artists: const [RemoteArtist(name: 'X')]));
      w.rememberServiceTrack(RemoteTrack(service: 'tidal', id: 't$n', title: 'Song $n', artists: const [RemoteArtist(name: 'X')]));
      MatchStore(db).confirm(id, 'tidal', 't$n');
      editor.addTracks(p, [id]);
    }
    SyncStore(db).addTarget(p, 'tidal');

    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roadtrip'));
    await tester.pumpAndSettle();
    expect(find.textContaining('noch nie übertragen'), findsOneWidget);

    await tester.tap(find.text('Nach Tidal synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.text('Die Playlist wird in Tidal neu angelegt.'), findsOneWidget);
    expect(find.text('2 hinzufügen'), findsOneWidget);
    await tester.tap(find.text('2 hinzufügen'));
    await tester.pumpAndSettle();
    expect(find.text('Song 1 – X'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fertig: 2 hinzugefügt'), findsOneWidget);
    expect(tidal.playlists.values.single.map((i) => i.trackId), ['t1', 't2']);
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(find.textContaining('zuletzt'), findsOneWidget);

    // Zweiter Sync: nichts zu tun.
    await tester.tap(find.text('Nach Tidal synchronisieren'));
    await tester.pumpAndSettle();
    expect(find.text('Alles synchron – nichts zu tun.'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sync-Ziel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Protokoll'));
    await tester.pumpAndSettle();
    expect(find.textContaining('+2 −0'), findsOneWidget);
  });
}
