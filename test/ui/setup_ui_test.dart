import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_info.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/app/secret_backend.dart';
import 'package:musichub/core/secrets/secret_store.dart';
import 'package:musichub/ui/app.dart';
import 'package:musichub/ui/screens/settings_screen.dart';

class _BrokenStore implements SecretStore {
  @override
  Future<String?> read(String key) => throw Exception('kein Secret-Service');
  @override
  Future<void> write(String key, String value) => throw Exception('kein Secret-Service');
  @override
  Future<void> delete(String key) => throw Exception('kein Secret-Service');
}

void main() {
  Future<void> start(WidgetTester tester, AppServices services) async {
    tester.view.physicalSize = const Size(1300, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(services.dispose);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
  }

  testWidgets('Erststart: Assistent führt durch Tidal und Last.fm', (tester) async {
    final services = AppServices.inMemory(firstRun: true);
    await start(tester, services);
    expect(find.text('Willkommen bei MusicHub'), findsOneWidget);

    await tester.tap(find.text('Los geht’s'));
    await tester.pumpAndSettle();
    expect(find.text('Welche Dienste nutzt du?'), findsOneWidget);
    // Ohne Auswahl geht es nicht weiter.
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Weiter')).onPressed, isNull);
    await tester.tap(find.text('Tidal'));
    await tester.tap(find.text('Last.fm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();

    expect(find.text('Tidal verbinden'), findsOneWidget);
    expect(find.text('http://127.0.0.1:43822/callback'), findsOneWidget);
    expect(find.text('Schritt 3 von 5'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'x');
    await tester.tap(find.text('Verbinden und testen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('8–64 Zeichen'), findsOneWidget);

    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tidal gibt keine Hörhistorie heraus'), findsOneWidget);
    expect(find.text('API-Key anlegen'), findsWidgets);

    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Fast fertig'), findsOneWidget);
    expect(find.text('nicht eingerichtet'), findsNWidgets(3));
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();

    expect(find.text('Willkommen bei MusicHub'), findsNothing);
    expect(services.needsSetup, isFalse);
  });

  testWidgets('„Später einrichten“ und später aus den Einstellungen öffnen', (tester) async {
    final services = AppServices.inMemory(firstRun: true);
    await start(tester, services);
    await tester.tap(find.text('Später einrichten'));
    await tester.pumpAndSettle();
    expect(services.needsSetup, isFalse);

    await tester.tap(find.text('Einstellungen').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Einrichtungsassistent öffnen'),
      300,
      scrollable: find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Fehlerbericht exportieren'), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);
    expect(find.text('Schlüsselspeicher des Systems'), findsOneWidget);
    await tester.ensureVisible(find.text('Einrichtungsassistent öffnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Einrichtungsassistent öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Willkommen bei MusicHub'), findsOneWidget);
  });

  testWidgets('wer schon Daten hat, bekommt keinen Assistenten', (tester) async {
    final services = AppServices.inMemory(firstRun: true);
    await services.tidal.setClientId('abcdefgh12');
    await start(tester, services);
    expect(find.text('Willkommen bei MusicHub'), findsNothing);
  });

  testWidgets('Linux ohne Schlüsselspeicher: Passwort festlegen', (tester) async {
    late SecretBackend backend;
    final services = AppServices.inMemory(
      secretBackend: (db) => backend = SecretBackend(db: db, system: _BrokenStore(), iterations: 1000),
    );
    await tester.runAsync(backend.init);
    await start(tester, services);
    expect(find.text('Kein Schlüsselspeicher gefunden'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Passwort'), 'kurz');
    await tester.enterText(find.widgetWithText(TextField, 'Passwort wiederholen'), 'kurz');
    await tester.tap(find.text('Passwort festlegen'));
    await tester.pumpAndSettle();
    expect(find.text('Bitte mindestens 8 Zeichen.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Passwort'), 'langes-passwort');
    await tester.enterText(find.widgetWithText(TextField, 'Passwort wiederholen'), 'langes-passwort');
    await tester.runAsync(() async {
      await tester.tap(find.text('Passwort festlegen'));
      // PBKDF2 läuft im Isolate: echte Zeit abwarten.
      for (var i = 0; i < 50 && backend.state != SecretState.password; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(backend.state, SecretState.password);
    expect(find.text('Bibliothek'), findsWidgets);
  });
}
