import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/ui/app.dart';

void main() {
  late AppServices services;

  setUp(() => services = AppServices.inMemory());
  tearDown(() => services.dispose());

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
  }

  testWidgets('Desktop: Seitenleiste mit allen Bereichen', (tester) async {
    await pumpAt(tester, const Size(1000, 700));
    expect(find.byType(NavigationRail), findsOneWidget);
    for (final label in ['Bibliothek', 'Playlists', 'Prüfliste', 'Sync', 'Statistiken', 'Einstellungen']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('Desktop: Einstellungen zeigen DB-Infos und Backup', (tester) async {
    await pumpAt(tester, const Size(1000, 900));
    await tester.tap(find.text('Einstellungen').first);
    await tester.pumpAndSettle();
    final scrollable =
        find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Backup jetzt erstellen'), 200, scrollable: scrollable);
    expect(find.text('Schema-Version ${services.database.schemaVersion}'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(services.database.deviceId), 200, scrollable: scrollable);
    expect(find.text(services.database.deviceId), findsOneWidget);
  });

  testWidgets('Sync-Bereich: ohne Ziele Hinweis und Weg zu den Playlists', (tester) async {
    await pumpAt(tester, const Size(1000, 700));
    await tester.tap(find.text('Sync').first);
    await tester.pumpAndSettle();
    expect(find.text('Noch keine Playlist wird übertragen'), findsOneWidget);

    await tester.tap(find.text('Zu den Playlists'));
    await tester.pumpAndSettle();
    expect(find.text('Neue Playlist'), findsOneWidget);
  });

  testWidgets('Schmal (Handy): Menü statt Seitenleiste', (tester) async {
    await pumpAt(tester, const Size(400, 800));
    expect(find.byType(NavigationRail), findsNothing);

    await tester.tap(find.byTooltip('Navigationsmenü öffnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statistiken'));
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('Noch keine Hörhistorie'), findsOneWidget);
  });
}
