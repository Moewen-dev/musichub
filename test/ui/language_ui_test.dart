import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/app/language_setting.dart';
import 'package:musichub/l10n/l10n.dart';
import 'package:musichub/ui/app.dart';
import 'package:musichub/ui/screens/stats_screen.dart';

void main() {
  late AppServices services;

  setUp(() => services = AppServices.inMemory());
  tearDown(() {
    services.dispose();
    L10n.current = lookupAppLocalizations(const Locale('de'));
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
  }

  testWidgets('Sprache in den Einstellungen umschalten: Englisch und zurück zur Systemsprache', (tester) async {
    await pumpApp(tester);
    expect(find.text('Bibliothek'), findsWidgets);

    await tester.tap(find.text('Einstellungen').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byIcon(Icons.translate), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byTooltip('Sprache'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    for (final label in ['Library', 'Playlists', 'Review', 'Sync', 'Statistics', 'Settings']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Bibliothek'), findsNothing);
    expect(L10n.current.navLibrary, 'Library', reason: 'Code ohne BuildContext folgt der Sprache');
    expect(services.database.getMeta(LanguageSetting.key), 'en');

    await tester.tap(find.byTooltip('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System language').last);
    await tester.pumpAndSettle();
    // Die Testumgebung meldet Deutsch als Systemsprache.
    expect(find.text('Bibliothek'), findsWidgets);
    expect(services.database.getMeta(LanguageSetting.key), 'system');
  });

  testWidgets('Gespeicherte Sprache gilt beim nächsten Start', (tester) async {
    services.language.set(const Locale('en'));
    final reopened = LanguageSetting(services.database);
    expect(reopened.value, const Locale('en'));

    await pumpApp(tester);
    expect(find.text('Library'), findsWidgets);
  });

  test('Systemsprache: Englisch nur bei englischem System, sonst Deutsch', () {
    expect(LanguageSetting.resolve(const [Locale('en', 'US')]), const Locale('en'));
    expect(LanguageSetting.resolve(const [Locale('de', 'AT'), Locale('en')]), const Locale('de'));
    expect(LanguageSetting.resolve(const [Locale('fr'), Locale('en')]), const Locale('en'));
    expect(LanguageSetting.resolve(const [Locale('fr')]), const Locale('de'));
    expect(LanguageSetting.resolve(null), const Locale('de'));
  });

  test('Zahlen und Pluralformen folgen der Sprache', () {
    L10n.current = lookupAppLocalizations(const Locale('de'));
    expect(formatCount(12345), '12.345');
    expect(formatHours(3 * 3600 * 1000), '3,0 h');
    expect(L10n.current.songCount(1), '1 Song');
    expect(L10n.current.songCount(3), '3 Songs');

    L10n.current = lookupAppLocalizations(const Locale('en'));
    expect(formatCount(12345), '12,345');
    expect(formatHours(3 * 3600 * 1000), '3.0 h');
    expect(L10n.current.songCount(1), '1 song');
    expect(L10n.current.addToPlaylistTitle(2), 'Add 2 songs to playlist');
  });
}
