import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/playlist_editor.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/ui/app.dart';

void main() {
  late AppServices services;

  setUp(() => services = AppServices.inMemory());
  tearDown(() => services.dispose());

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1100, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
  }

  void seedDuplicate() {
    final w = LibraryWriter(services.database);
    w.upsertTrack(const RemoteTrack(service: 'spotify', id: 's1', title: 'Halo', artists: [RemoteArtist(name: 'Beyoncé')]));
    w.upsertTrack(const RemoteTrack(
      service: 'tidal',
      id: 't1',
      title: 'Halo',
      artists: [RemoteArtist(name: 'Beyoncé')],
      durationMs: 261000,
    ));
  }

  testWidgets('Duplikat zusammenführen und per Snackbar rückgängig machen', (tester) async {
    seedDuplicate();
    await pump(tester);
    await tester.tap(find.text('Prüfliste').first);
    await tester.pumpAndSettle();
    expect(find.text('Doppelte Songs'), findsOneWidget);
    expect(find.textContaining('Welcher Song bleibt?'), findsOneWidget);

    await tester.tap(find.text('Zusammenführen'));
    await tester.pumpAndSettle();
    expect(LibraryQuery(services.database).trackCount(), 1);
    expect(find.text('Keine doppelten Songs gefunden.'), findsOneWidget);

    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    expect(LibraryQuery(services.database).trackCount(), 2);
    expect(find.textContaining('Welcher Song bleibt?'), findsOneWidget);
  });

  testWidgets('Strg+Z macht die letzte Bearbeitung rückgängig', (tester) async {
    final editor = PlaylistEditor(services.database);
    editor.create('Erste');
    editor.create('Zweite');
    await pump(tester);
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    expect(find.text('Zweite'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.text('Rückgängig: Playlist „Zweite“ angelegt'), findsOneWidget);
    expect(find.text('Zweite'), findsNothing);
    expect(find.text('Erste'), findsOneWidget);
  });
}
