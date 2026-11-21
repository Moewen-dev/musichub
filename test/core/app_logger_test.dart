import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/log/app_logger.dart';

void main() {
  group('mask', () {
    test('maskiert Bearer-Tokens', () {
      expect(
        AppLogger.mask('Authorization: Bearer abc.DEF-123_xyz='),
        'Authorization: Bearer ***',
      );
    });

    test('maskiert Token-Felder in JSON und Query-Strings', () {
      expect(
        AppLogger.mask('{"access_token":"geheim","refresh_token": "auch", "expires_in": 3600}'),
        '{"access_token":"***","refresh_token": "***", "expires_in": 3600}',
      );
      expect(
        AppLogger.mask('/callback?code=XYZ123&state=ok'),
        '/callback?code=***&state=ok',
      );
      expect(AppLogger.mask('code_verifier=abc'), 'code_verifier=***');
    });

    test('lässt normale Texte unverändert', () {
      const text = 'Import von 120 Playlists abgeschlossen (encode=utf8)';
      expect(AppLogger.mask(text), text);
    });
  });

  test('schreibt, filtert nach Level und rotiert', () {
    final dir = Directory.systemTemp.createTempSync('musichub_log_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final logger = AppLogger(directory: dir, maxBytes: 200, maxFiles: 3);

    logger.debug('t', 'wird nicht geschrieben');
    logger.info('t', 'Bearer geheim123');
    final first = logger.currentFile.readAsStringSync();
    expect(first, isNot(contains('nicht geschrieben')));
    expect(first, contains('Bearer ***'));
    expect(first, isNot(contains('geheim123')));

    for (var i = 0; i < 50; i++) {
      logger.info('t', 'Zeile $i mit etwas Text, damit rotiert wird');
    }
    final files = dir.listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toSet();
    expect(files, {'musichub.log', 'musichub.1.log', 'musichub.2.log'});
  });
}
