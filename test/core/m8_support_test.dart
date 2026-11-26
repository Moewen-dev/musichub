import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/app/error_report.dart';
import 'package:musichub/app/friendly_errors.dart';
import 'package:musichub/app/update_check.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/net/api_client.dart';
import 'package:musichub/core/net/oauth.dart';
import 'package:musichub/services/lastfm/lastfm_api.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  group('Versionen', () {
    test('vergleichen', () {
      expect(parseVersion('v1.2.3+4'), [1, 2, 3]);
      expect(parseVersion('0.2'), [0, 2, 0]);
      expect(parseVersion('neu'), isNull);
      expect(isNewerVersion('0.2.0', '0.1.9'), isTrue);
      expect(isNewerVersion('0.10.0', '0.9.0'), isTrue);
      expect(isNewerVersion('0.1.0', '0.1.0'), isFalse);
      expect(isNewerVersion('0.0.9', '0.1.0'), isFalse);
      expect(isNewerVersion('kaputt', '0.1.0'), isFalse);
    });
  });

  group('Update-Prüfung', () {
    late HttpServer server;
    var status = 200;
    var body = '';

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        req.response.statusCode = status;
        req.response.write(body);
        await req.response.close();
      });
    });
    tearDown(() => server.close(force: true));

    UpdateChecker checker() => UpdateChecker(
          db: db,
          url: Uri.parse('http://127.0.0.1:${server.port}/latest.json'),
          currentVersion: '0.1.0',
        );

    test('neuere Version → Hinweis; „Später“ merkt sich die Version', () async {
      body = jsonEncode({'version': '0.2.0', 'url': 'https://example.org/dl/', 'notes': 'Installer'});
      final c = checker();
      final info = await c.check();
      expect(info?.version, '0.2.0');
      expect(info?.url.toString(), 'https://example.org/dl/');
      expect(info?.notes, 'Installer');
      c.dismiss(info!);
      expect(await c.check(), isNull);
      expect(await c.check(includeDismissed: true), isNotNull);
      body = jsonEncode({'version': '0.3.0', 'url': 'https://example.org/dl/'});
      expect((await c.check())?.version, '0.3.0');
      c.close();
    });

    test('gleiche Version, kaputte Datei, Serverfehler → still', () async {
      final c = checker();
      body = jsonEncode({'version': '0.1.0', 'url': 'https://example.org/'});
      expect(await c.check(), isNull);
      body = '<html>';
      expect(await c.check(), isNull);
      body = jsonEncode({'version': '9.0.0', 'url': 'javascript:alert(1)'});
      expect(await c.check(), isNull);
      status = 404;
      expect(await c.check(), isNull);
      c.close();
    });
  });

  group('Fehlerbericht', () {
    test('ohne persönliche Daten', () {
      final report = ErrorReport(
        db: db,
        personalNames: ['tom_hört'],
        homeDirectory: r'C:\Users\Tom',
      );
      final text = report.anonymize([
        r'Start, Datenordner: C:\Users\Tom\AppData\Roaming\musichub',
        'Import gestartet für Konto 31abcxyz (DE)',
        'Playlist "Sommer mit Anna" nicht lesbar (HTTP 403)',
        'Verbunden als tom_hört, Mail tom@example.org',
        'Client 0123456789abcdef0123456789abcdef',
        'GET /2.0/?method=user.getrecenttracks&user=tom_x&api_key=abc HTTP 500',
        '3 Radio(s)/Mix(e) übersprungen: My Mix 1, Daily Anna',
        'Authorization: Bearer AT.secret',
      ].join('\n'));
      for (final leak in ['Tom', 'tom_hört', '31abcxyz', 'Anna', 'tom@example.org', '0123456789abcdef', 'tom_x', 'abc ', 'AT.secret']) {
        expect(text, isNot(contains(leak)), reason: leak);
      }
      expect(text, contains('HTTP 403'));
      expect(text, contains('HTTP 500'));
    });

    test('Abschnitte, Jobs und Protokoll (neueste zuletzt)', () {
      final dir = Directory.systemTemp.createTempSync('mh_report');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/musichub.1.log').writeAsStringSync('alt\n');
      File('${dir.path}/musichub.log').writeAsStringSync('neu\n');
      db.raw.execute(
        "INSERT INTO job (id, type, payload_json, status, progress, error, created_at, updated_at) "
        "VALUES ('j1', 'tidal.import', '{}', 'failed', 0.5, 'Tidal ist gerade gestört.', 1, 2)",
      );
      final text = ErrorReport(
        db: db,
        logDirectory: dir,
        connections: {'Tidal': 'verbunden'},
        now: () => DateTime(2026, 11, 26),
      ).build();
      expect(text, contains('== System =='));
      expect(text, contains('Tidal: verbunden'));
      expect(text, contains('Songs: 0'));
      expect(text, contains('tidal.import  failed (50 %)  Tidal ist gerade gestört.'));
      expect(text.indexOf('alt'), lessThan(text.indexOf('neu')));
      expect(ErrorReport(db: db, now: () => DateTime(2026, 1, 5)).suggestedFileName(),
          'musichub-fehlerbericht-2026-01-05.txt');
    });
  });

  group('Verständliche Fehler', () {
    test('typische Fälle', () {
      expect(friendlyError(OAuthException('x', code: 'access_denied')), contains('abgelehnt'));
      expect(friendlyError(OAuthException('Zeitüberschreitung bei der Anmeldung')), contains('Redirect-URI'));
      expect(friendlyError(OAuthException('Invalid redirect URI', code: 'invalid_request')),
          contains('Redirect-URI stimmt nicht'));
      expect(friendlyError(OAuthException('Invalid client', code: 'invalid_client')), contains('Client-ID'));
      expect(friendlyError(ApiException('GET', Uri.parse('https://api/me'), 403, ''), service: 'Spotify'),
          contains('User Management'));
      expect(friendlyError(ApiException('GET', Uri.parse('https://api/me'), 403, ''), service: 'Tidal'),
          contains('Scopes'));
      expect(friendlyError(ApiException('GET', Uri.parse('https://api/me'), 503, ''), service: 'Tidal'),
          'Tidal ist gerade gestört. Bitte später noch einmal versuchen.');
      expect(friendlyError(const SocketException('Failed host lookup')), contains('Internetverbindung'));
      expect(friendlyError(LastfmException(17, 'Login')), contains('verbirgt'));
      expect(friendlyJobError(ApiException('GET', Uri.parse('https://x'), 429, ''), 'tidal.import'),
          contains('Tidal meldet zu viele Anfragen'));
    });
  });
}
