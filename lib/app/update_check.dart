import 'dart:convert';
import 'dart:io';

import '../core/db/app_database.dart';
import '../core/log/app_logger.dart';

/// Inhalt der `latest.json`, die die Release-Pipeline an jedes GitHub-Release
/// hängt (siehe `.github/workflows/release.yml`):
///
/// ```json
/// {"version": "0.2.0", "url": "https://github.com/…/releases/tag/v0.2.0", "notes": "Was neu ist"}
/// ```
class UpdateInfo {
  const UpdateInfo({required this.version, required this.url, this.notes});

  final String version;
  final Uri url;
  final String? notes;

  static UpdateInfo? tryParse(Object? json) {
    if (json is! Map) return null;
    final version = json['version'];
    final url = Uri.tryParse('${json['url'] ?? ''}');
    if (version is! String || parseVersion(version) == null) return null;
    if (url == null || !(url.isScheme('https') || url.isScheme('http'))) return null;
    final notes = json['notes'];
    return UpdateInfo(version: version, url: url, notes: notes is String && notes.trim().isNotEmpty ? notes : null);
  }
}

/// `1.2.3` (auch `v1.2.3`, `1.2.3+4`, `1.2`) → [1, 2, 3]. Ungültig: `null`.
List<int>? parseVersion(String v) {
  final m = RegExp(r'^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:[+-].*)?$').firstMatch(v.trim());
  if (m == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(m[i] ?? '0')];
}

/// Ist [candidate] neuer als [current]?
bool isNewerVersion(String candidate, String current) {
  final a = parseVersion(candidate), b = parseVersion(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// Fragt beim Start die `latest.json` ab. Kein automatisches Installieren,
/// nur ein Hinweis. Fehler (offline, Server weg) bleiben still im Protokoll.
class UpdateChecker {
  UpdateChecker({
    required this.db,
    required this.url,
    required this.currentVersion,
    HttpClient? client,
    AppLogger? logger,
  })  : _client = client ?? HttpClient(),
        _logger = logger ?? AppLogger.silent;

  static const dismissedKey = 'update.dismissed';

  final AppDatabase db;
  final Uri url;
  final String currentVersion;
  final HttpClient _client;
  final AppLogger _logger;

  /// Neue Version oder `null`. Mit [includeDismissed] auch eine Version, die
  /// schon einmal weggeklickt wurde (Knopf „Nach Updates suchen“).
  Future<UpdateInfo?> check({bool includeDismissed = false}) async {
    try {
      _client.connectionTimeout = const Duration(seconds: 10);
      final request = await _client.getUrl(url);
      request.headers.set(HttpHeaders.userAgentHeader, 'MusicHub/$currentVersion');
      final response = await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        await response.drain<void>();
        _logger.warning('update', 'latest.json: HTTP ${response.statusCode}');
        return null;
      }
      final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 15));
      final info = UpdateInfo.tryParse(jsonDecode(body));
      if (info == null) {
        _logger.warning('update', 'latest.json hat ein unbekanntes Format');
        return null;
      }
      if (!isNewerVersion(info.version, currentVersion)) return null;
      if (!includeDismissed && db.getMeta(dismissedKey) == info.version) return null;
      _logger.info('update', 'Neue Version verfügbar: ${info.version}');
      return info;
    } on Object catch (e) {
      _logger.warning('update', 'Update-Prüfung fehlgeschlagen', e);
      return null;
    }
  }

  /// „Später“: Hinweis für diese Version nicht mehr automatisch zeigen.
  void dismiss(UpdateInfo info) => db.setMeta(dismissedKey, info.version);

  void close() => _client.close(force: true);
}
