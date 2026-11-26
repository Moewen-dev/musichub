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
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
  }

  void seed() {
    final w = LibraryWriter(services.database);
    final ids = [
      for (final (id, title) in [('t1', 'One More Time'), ('t2', 'Aerodynamic')])
        w.upsertTrack(RemoteTrack(service: 'tidal', id: id, title: title, artists: const [RemoteArtist(name: 'Daft Punk')])),
    ];
    final p = w.upsertPlaylist(const RemotePlaylist(service: 'tidal', id: 'p', name: 'DnB'));
    w.replacePlaylistItems(p.id, [for (final id in ids) RemoteEntry(id)]);
  }

  testWidgets('Playlist anlegen, Song aus der Bibliothek hinzufügen und wieder entfernen', (tester) async {
    seed();
    await pump(tester);

    // Song über das Menü in der Bibliothek zu einer neuen Playlist hinzufügen.
    await tester.tap(find.byTooltip('Aktionen').first);
    await tester.pumpAndSettle();
    expect(find.text('In Tidal anhören'), findsOneWidget);
    await tester.tap(find.text('Zu Playlist hinzufügen …'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neue Playlist …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Roadtrip');
    await tester.tap(find.text('Anlegen'));
    await tester.pumpAndSettle();
    expect(find.text('Zu „Roadtrip“ hinzugefügt'), findsOneWidget);

    // Playlists: eigene zuerst, öffnen, Song entfernen.
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    final names = LibraryQuery(services.database).playlists().map((p) => p.name);
    expect(names, ['Roadtrip', 'DnB']);
    await tester.tap(find.text('Roadtrip'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_indicator), findsOneWidget);

    await tester.tap(find.byTooltip('Aktionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aus Playlist entfernen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Noch leer'), findsOneWidget);
  });

  testWidgets('Mehrfachauswahl: zwei Songs auf einmal hinzufügen', (tester) async {
    seed();
    await pump(tester);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 ausgewählt'), findsOneWidget);
    await tester.tap(find.byTooltip('Alle auswählen')); // kompakte Leiste
    await tester.pumpAndSettle();
    expect(find.text('2 ausgewählt'), findsOneWidget);

    await tester.tap(find.byTooltip('Zu Playlist hinzufügen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neue Playlist …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Beides');
    await tester.tap(find.text('Anlegen'));
    await tester.pumpAndSettle();

    expect(find.text('2 ausgewählt'), findsNothing, reason: 'Auswahl wird danach aufgehoben');
    final q = LibraryQuery(services.database);
    final own = q.playlists().firstWhere((p) => p.name == 'Beides');
    expect(q.tracks(playlistId: own.id).map((r) => r.title), ['Aerodynamic', 'One More Time']);
  });

  testWidgets('Playlist in neuen Ordner verschieben', (tester) async {
    seed();
    await pump(tester);
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Playlist-Aktionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Ordner verschieben …'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neuer Ordner …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Elektronisch');
    await tester.tap(find.text('Anlegen'));
    await tester.pumpAndSettle();

    expect(find.text('Elektronisch'), findsOneWidget);
    expect(find.text('1 Playlist'), findsNWidgets(2)); // Kopfzeile und Ordner
    final q = LibraryQuery(services.database);
    expect(q.playlists().single.folderId, q.folders().single.id);
  });

  testWidgets('Drag & Drop sortiert die eigene Playlist dauerhaft um', (tester) async {
    seed();
    final q = LibraryQuery(services.database);
    final editor = PlaylistEditor(services.database);
    final own = editor.copyAsOwn(q.playlists().single.id, 'Mix'); // One More Time, Aerodynamic
    await pump(tester);
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mix'));
    await tester.pumpAndSettle();

    final handle = find.byIcon(Icons.drag_indicator).first;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(q.tracks(playlistId: own).map((r) => r.title), ['Aerodynamic', 'One More Time']);
  });

  testWidgets('importierte Playlist: schreibgeschützt, Kopie ist bearbeitbar', (tester) async {
    seed();
    await pump(tester);
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DnB'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Importierte Playlist'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNothing);

    await tester.tap(find.text('Als eigene Playlist kopieren'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'DnB eigene');
    await tester.tap(find.text('Kopieren'));
    await tester.pumpAndSettle();
    expect(find.text('DnB eigene'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNWidgets(2));
  });
}
