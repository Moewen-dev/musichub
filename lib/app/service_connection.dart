import 'package:flutter/foundation.dart';

import '../core/log/app_logger.dart';
import '../core/net/api_client.dart';
import '../core/net/oauth.dart';
import '../core/net/token_manager.dart';
import '../core/secrets/secret_store.dart';
import '../l10n/l10n.dart';

/// Beschreibt einen per OAuth-PKCE angebundenen Dienst.
class ServiceDefinition {
  const ServiceDefinition({
    required this.id,
    required this.label,
    required this.apiBase,
    required this.oauth,
    required this.isValidClientId,
    required this.clientIdHint,
    required this.loadUserName,
    this.defaultHeaders = const {},
  });

  final String id;
  final String label;
  final Uri apiBase;
  final OAuthConfig Function(String clientId) oauth;
  final bool Function(String clientId) isValidClientId;

  /// Fehlermeldung bei ungültiger Client-ID.
  /// Hinweis zum Format der Client-ID, in der Oberflächensprache.
  final String Function(AppLocalizations) clientIdHint;

  /// Liest den Anzeigenamen des angemeldeten Nutzers.
  final Future<String?> Function(ApiClient client) loadUserName;
  final Map<String, String> defaultHeaders;
}

/// Zustand einer Dienst-Verbindung (Client-ID, Anmeldung, Nutzername).
class ServiceConnection extends ChangeNotifier {
  ServiceConnection(
    this.definition, {
    required this.secrets,
    required this.openBrowser,
    AppLogger? logger,
  }) : _logger = logger ?? AppLogger.silent;

  final ServiceDefinition definition;
  final SecretStore secrets;
  final Future<void> Function(Uri url) openBrowser;
  final AppLogger _logger;

  String? _clientId;
  bool _connected = false;
  String? _userName;
  TokenManager? _tokens;

  String get _clientIdKey => '${definition.id}.client_id';
  String get _userKey => '${definition.id}.user';

  String? get clientId => _clientId;
  bool get hasClientId => _clientId != null;
  bool get isConnected => _connected;
  String? get userName => _userName;

  Future<void> load() async {
    _clientId = await secrets.read(_clientIdKey);
    _userName = await secrets.read(_userKey);
    _connected = _clientId != null && await _tokenManager()!.isConnected;
    notifyListeners();
  }

  /// Speichert die Client-ID der eigenen Entwickler-App. Eine geänderte ID
  /// beendet eine bestehende Verbindung.
  Future<void> setClientId(String value) async {
    final id = value.trim();
    if (!definition.isValidClientId(id)) throw ArgumentError(definition.clientIdHint(L10n.current));
    if (id == _clientId) return;
    if (_connected) await disconnect();
    _clientId = id;
    _tokens = null;
    await secrets.write(_clientIdKey, id);
    notifyListeners();
  }

  /// Öffnet die Anmeldung im Browser. [cancel] bricht das Warten ab.
  Future<void> connect({Future<void>? cancel}) async {
    final tokens = _tokenManager();
    if (tokens == null) throw StateError('Zuerst die Client-ID eintragen.');
    await tokens.connect(openBrowser: openBrowser, cancel: cancel);
    _connected = true;
    try {
      _userName = await definition.loadUserName(client());
      if (_userName != null) await secrets.write(_userKey, _userName!);
    } on Object catch (e) {
      _logger.warning(definition.id, 'Profil konnte nicht geladen werden', e);
    }
    notifyListeners();
  }

  /// Verbindungstest: liest das Profil und wirft bei Fehlern (z. B. 403,
  /// wenn das Konto in der Entwickler-App nicht freigeschaltet ist).
  Future<String?> test() async {
    final name = await definition.loadUserName(client());
    if (name != null && name != _userName) {
      _userName = name;
      await secrets.write(_userKey, name);
      notifyListeners();
    }
    return name;
  }

  Future<void> disconnect() async {
    await _tokenManager()?.disconnect();
    await secrets.delete(_userKey);
    _connected = false;
    _userName = null;
    notifyListeners();
  }

  /// HTTP-Client mit automatischer Token-Erneuerung.
  ApiClient client() {
    final tokens = _tokenManager();
    if (tokens == null) {
      throw OAuthException('${definition.label} ist nicht eingerichtet', code: 'not_connected');
    }
    return ApiClient(
      baseUri: definition.apiBase,
      tokenProvider: tokens.accessToken,
      defaultHeaders: definition.defaultHeaders,
      logger: _logger,
      tag: definition.id,
    );
  }

  TokenManager? _tokenManager() {
    final id = _clientId;
    if (id == null) return null;
    return _tokens ??= TokenManager(
      service: definition.id,
      store: secrets,
      oauth: OAuthPkceClient(definition.oauth(id), logger: _logger),
    );
  }
}
