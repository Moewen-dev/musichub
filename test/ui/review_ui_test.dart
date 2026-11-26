import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/matching/match_scorer.dart';
import 'package:musichub/core/matching/match_store.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/ui/app.dart';

void main() {
  late AppServices services;

  setUp(() => services = AppServices.inMemory());
  tearDown(() => services.dispose());

  Future<void> openReview(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prüfliste').first);
    await tester.pumpAndSettle();
  }

  String seedReview() {
    final trackId = LibraryWriter(services.database).upsertTrack(const RemoteTrack(
      service: 'spotify',
      id: 's1',
      title: 'Halo',
      artists: [RemoteArtist(name: 'Beyoncé')],
      durationMs: 261000,
    ));
    const live = RemoteTrack(
      service: 'tidal',
      id: 'live',
      title: 'Halo',
      version: 'Live',
      artists: [RemoteArtist(name: 'Beyoncé')],
      durationMs: 262000,
    );
    final store = MatchStore(services.database);
    final input = MatchInput.fromRemote(live);
    final score = MatchScorer.score(store.trackInput(trackId)!, input);
    store.saveResult(trackId, 'tidal', [ScoredCandidate('live', input, score, remote: live)], MatchDecision.review);
    return trackId;
  }

  testWidgets('ohne Fälle: Hinweis und Abgleich nur lokal möglich', (tester) async {
    LibraryWriter(services.database).upsertTrack(const RemoteTrack(
      service: 'spotify',
      id: 's1',
      title: 'Song',
      artists: [RemoteArtist(name: 'X')],
    ));
    await openReview(tester);
    expect(find.text('Nichts zu prüfen'), findsOneWidget);
    final tidalButton = find.widgetWithText(FilledButton, 'Mit Tidal abgleichen');
    expect(tester.widget<FilledButton>(tidalButton).onPressed, isNull, reason: 'nicht verbunden');
    expect(find.widgetWithText(OutlinedButton, 'Nur lokal'), findsNWidgets(2));
  });

  testWidgets('Kandidat übernehmen entfernt den Fall', (tester) async {
    final trackId = seedReview();
    await openReview(tester);
    expect(find.text('Zu prüfen (1)'), findsOneWidget);
    expect(find.text('Halo (Live)'), findsOneWidget);
    expect(find.byTooltip('In Tidal anhören'), findsOneWidget);

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(find.text('Nichts zu prüfen'), findsOneWidget);
    expect(MatchStore(services.database).resolve(trackId, 'tidal'), 'live');
  });

  testWidgets('„Gibt es dort nicht“ merkt sich die Entscheidung', (tester) async {
    final trackId = seedReview();
    await openReview(tester);
    await tester.tap(find.text('Gibt es dort nicht'));
    await tester.pumpAndSettle();
    expect(find.text('Nichts zu prüfen'), findsOneWidget);
    final store = MatchStore(services.database);
    expect(store.resolve(trackId, 'tidal'), isNull);
    expect(store.stats('tidal').missing, 1);
  });
}
