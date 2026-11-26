import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../core/db/app_database.dart';
import '../core/db/synced_writer.dart';
import '../core/history/history_store.dart';
import '../core/log/app_logger.dart';
import '../core/net/api_client.dart';
import '../core/secrets/secret_store.dart';
import '../services/lastfm/lastfm_api.dart';
import '../services/lastfm/lastfm_importer.dart';

/// Last.fm-Zugang: Nutzername (in `meta`) und eigener API-Key (im
/// Schlüsselspeicher, wie die Client-IDs der anderen Dienste).
class LastfmAccount extends ChangeNotifier {
  LastfmAccount({
    required this.secrets,
    required this.db,
    AppLogger? logger,
    Uri? apiBase,
    this.apiOptions,
  })  : _logger = logger ?? AppLogger.silent,
        _apiBase = apiBase ?? LastfmConfig.apiBase;

  static const keySecret = 'lastfm.api_key';
  static const userMeta = 'lastfm.user';

  final SecretStore secrets;
  final AppDatabase db;
  final AppLogger _logger;
  final Uri _apiBase;

  /// Für Tests: z. B. ohne Pausen zwischen Anfragen.
  final LastfmApi Function(ApiClient client, String apiKey)? apiOptions;

  String? _apiKey;
  String? get user => db.getMeta(userMeta);
  bool get isConfigured => user != null && _apiKey != null;

  Future<void> load() async {
    _apiKey = await secrets.read(keySecret);
    notifyListeners();
  }

  LastfmApi api([String? apiKey]) {
    final key = apiKey ?? _apiKey;
    if (key == null) throw StateError('Last.fm ist nicht eingerichtet');
    final client = ApiClient(baseUri: _apiBase, logger: _logger, tag: 'lastfm');
    return apiOptions?.call(client, key) ?? LastfmApi(client, key);
  }

  /// Prüft Nutzer und Key (auch, ob die Hörhistorie lesbar ist) und
  /// speichert beides. Wirft [LastfmException] mit verständlicher Meldung.
  Future<LastfmUser> connect(String user, String apiKey) async {
    final key = apiKey.trim();
    final api = this.api(key);
    final info = await api.userInfo(user.trim());
    await api.recentTracks(info.name, limit: 1);
    await secrets.write(keySecret, key);
    _apiKey = key;
    db.setMeta(userMeta, info.name);
    _logger.info('lastfm', 'Verbunden (${info.playcount} Scrobbles)');
    notifyListeners();
    return info;
  }

  /// Trennt die Verbindung. Importierte Scrobbles bleiben erhalten.
  Future<void> disconnect() async {
    await secrets.delete(keySecret);
    _apiKey = null;
    db.raw.execute('DELETE FROM meta WHERE key = ?', [userMeta]);
    notifyListeners();
  }

  /// Löscht alle aus Last.fm importierten Daten (Nutzungsbedingungen: nach
  /// Ende der Nutzung löschen). Gibt die Zahl gelöschter Scrobbles zurück.
  int deleteData() {
    final w = SyncedWriter(db);
    final ids = [
      for (final r in db.raw.select(
        'SELECT id FROM play_event WHERE source = ? AND deleted_at IS NULL',
        [HistoryStore.lastfm],
      ))
        r['id'] as String,
    ];
    db.transaction(() {
      for (final id in ids) {
        w.update('play_event', id, {'deleted_at': w.nowMs});
      }
      db.raw.execute('DELETE FROM lastfm_track_info');
      db.raw.execute('DELETE FROM meta WHERE key = ?', [LastfmImporter.lastTsKey]);
    });
    _logger.info('lastfm', '${ids.length} Scrobbles gelöscht');
    notifyListeners();
    return ids.length;
  }
}
