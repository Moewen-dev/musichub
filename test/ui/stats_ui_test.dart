import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/core/history/history_store.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/ui/app.dart';
import 'package:musichub/ui/screens/stats_screen.dart';

void main() {
  late AppServices services;

  setUp(() => services = AppServices.inMemory());
  tearDown(() => services.dispose());

  Future<void> openStats(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1300, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statistiken').first);
    await tester.pumpAndSettle();
  }

  testWidgets('Top-Songs, Diagramm, Als Playlist speichern', (tester) async {
    final db = services.database;
    final inLibrary = LibraryWriter(db).upsertTrack(const RemoteTrack(
        service: 'spotify', id: 'sp1', title: 'One More Time', artists: [RemoteArtist(name: 'Daft Punk')]));
    final now = DateTime.now().toUtc();
    final store = HistoryStore(db);
    store.insert(HistoryStore.spotify, [
      for (var i = 0; i < 3; i++)
        PlayRecord(ts: now.subtract(Duration(days: i + 1)), msPlayed: 3600000, title: 'One More Time', artist: 'Daft Punk', spotifyTrackId: 'sp1'),
      PlayRecord(ts: now.subtract(const Duration(days: 2)), msPlayed: 120000, title: 'Nicht da', artist: 'Niemand'),
    ], TrackLinker(db));
    store.insert(HistoryStore.lastfm, [
      PlayRecord(ts: now.subtract(const Duration(days: 40)), msPlayed: 0, title: 'Genesis', artist: 'Justice'),
    ], TrackLinker(db));

    await openStats(tester);
    expect(find.text('5'), findsWidgets, reason: 'Wiedergaben (12 Monate)');
    expect(find.text('3,0 h'), findsOneWidget);
    expect(find.text('One More Time'), findsOneWidget);
    expect(find.text('3×  ·  3,0 h'), findsOneWidget);
    expect(find.byType(ListeningChart), findsOneWidget);
    expect(find.text('Daten von Last.fm'), findsOneWidget);

    // 4 Wochen: der Last.fm-Scrobble von vor 40 Tagen fällt raus.
    await tester.tap(find.widgetWithText(ChoiceChip, '4 Wochen'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis'), findsNothing);
    expect(find.text('Hörzeit je Tag'), findsOneWidget);

    // Hover über eine Säule zeigt Wert.
    final chart = tester.getRect(find.byType(ListeningChart));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: chart.center);
    await gesture.moveTo(Offset(chart.right - 2, chart.center.dy));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wiedergaben', findRichText: true), findsWidgets);
    await gesture.removePointer();

    await tester.tap(find.text('Als Playlist speichern'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mit 1 Songs angelegt (1 ohne Bibliothekseintrag übersprungen)'), findsOneWidget);
    final playlist = LibraryQuery(db).playlists().single;
    expect(playlist.name, 'Top-Songs (letzte 4 Wochen)');
    expect(LibraryQuery(db).tracks(playlistId: playlist.id).single.trackId, inLibrary);

    await tester.tap(find.widgetWithText(SegmentedButton<int>, 'Künstler'));
    await tester.pumpAndSettle();
    expect(find.text('Daft Punk'), findsOneWidget);
  });

  testWidgets('ohne Daten: Hinweis mit Import-Knöpfen, Last.fm in den Einstellungen', (tester) async {
    await openStats(tester);
    expect(find.text('Noch keine Hörhistorie'), findsOneWidget);
    expect(find.text('Spotify-Hörhistorie importieren'), findsOneWidget);
    await tester.tap(find.text('Last.fm einrichten'));
    await tester.pumpAndSettle();
    expect(find.text('Last.fm'), findsOneWidget);
    expect(find.text('nicht eingerichtet'), findsOneWidget);
    expect(find.text('Hörhistorie importieren (ZIP/JSON)'), findsOneWidget);
  });
}
