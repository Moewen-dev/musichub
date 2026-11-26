import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/ui/app.dart';

/// Scroll-Bereich der Einstellungsliste (nicht der eines Textfelds).
Finder settingsList() =>
    find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first;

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
    for (final (id, title, artist) in [
      ('t1', 'One More Time', 'Daft Punk'),
      ('t2', 'Aerodynamic', 'Daft Punk'),
      ('t3', 'D.A.N.C.E.', 'Justice'),
    ]) {
      w.upsertTrack(RemoteTrack(
        service: 'spotify',
        id: id,
        title: title,
        artists: [RemoteArtist(name: artist)],
        durationMs: 215000,
      ));
    }
    final p = w.upsertPlaylist(const RemotePlaylist(service: 'spotify', id: 'p', name: 'Roadtrip'));
    final ids = services.database.raw.select('SELECT id FROM track ORDER BY title').map((r) => r['id'] as String);
    w.replacePlaylistItems(p.id, [for (final id in ids) RemoteEntry(id)]);
  }

  testWidgets('leere Bibliothek führt zu den Einstellungen', (tester) async {
    await pump(tester);
    expect(find.text('Deine Bibliothek ist noch leer'), findsOneWidget);
    await tester.tap(find.text('Zu den Einstellungen'));
    await tester.pumpAndSettle();
    expect(find.text('Mit Tidal verbinden'), findsOneWidget);
    final list = settingsList();
    await tester.scrollUntilVisible(find.text('Mit Spotify verbinden'), 200, scrollable: list);
    await tester.scrollUntilVisible(find.text('Datenexport importieren (ZIP)'), 200, scrollable: list);
    expect(find.text('Datenexport importieren (ZIP)'), findsOneWidget);
  });

  testWidgets('Bibliothek zeigt Songs und filtert per Suche', (tester) async {
    seed();
    await pump(tester);
    expect(find.text('3 Songs'), findsOneWidget);
    expect(find.text('One More Time'), findsOneWidget);
    expect(find.text('3:35'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'justice');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('1 von 3 Songs'), findsOneWidget);
    expect(find.text('D.A.N.C.E.'), findsOneWidget);
    expect(find.text('One More Time'), findsNothing);
  });

  testWidgets('Playlists: Liste und Detailansicht in Reihenfolge', (tester) async {
    seed();
    await pump(tester);
    await tester.tap(find.text('Playlists').first);
    await tester.pumpAndSettle();
    expect(find.text('Roadtrip'), findsOneWidget);
    expect(find.textContaining('3 Songs'), findsOneWidget);

    await tester.tap(find.text('Roadtrip'));
    await tester.pumpAndSettle();
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title! as Text).data)
        .toList();
    expect(titles, ['Aerodynamic', 'D.A.N.C.E.', 'One More Time']);
  });

  testWidgets('ungültige Spotify-Client-ID wird abgelehnt', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Einstellungen').first);
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Spotify-Client-ID');
    await tester.scrollUntilVisible(field, 200, scrollable: settingsList());
    await tester.enterText(field, 'falsch');
    await tester.ensureVisible(find.text('Speichern').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('32 Zeichen'), findsOneWidget);
    expect(services.spotify.hasClientId, isFalse);
  });

  testWidgets('Tidal-Client-ID speichern aktiviert „Verbinden“', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Einstellungen').first);
    await tester.pumpAndSettle();
    final connect = find.widgetWithText(FilledButton, 'Mit Tidal verbinden');
    expect(tester.widget<FilledButton>(connect).onPressed, isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Tidal-Client-ID'), 'AbCdEf123456');
    await tester.tap(find.text('Speichern').first);
    await tester.pumpAndSettle();
    expect(services.tidal.clientId, 'AbCdEf123456');
    expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);
    expect(find.text('http://127.0.0.1:43822/callback'), findsOneWidget);
  });
}
