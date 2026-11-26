import 'dart:async';
import 'dart:convert';

import '../secrets/secret_store.dart';
import 'oauth.dart';

/// Hält die Tokens eines Dienstes, erneuert sie bei Bedarf und speichert sie
/// im [SecretStore]. Gleichzeitige Refresh-Anfragen werden zu einer
/// zusammengefasst.
class TokenManager {
  TokenManager({
    required this.service,
    required this.store,
    required this.oauth,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final String service;
  final SecretStore store;
  final OAuthPkceClient oauth;
  final DateTime Function() _now;

  TokenSet? _cached;
  Future<TokenSet>? _refreshing;

  String get _key => 'oauth.$service';

  Future<bool> get isConnected async => (await _load()) != null;

  /// Startet die Anmeldung im Browser und speichert das Ergebnis.
  Future<void> connect({required Future<void> Function(Uri) openBrowser, Future<void>? cancel}) async {
    final tokens = await oauth.authorize(openBrowser: openBrowser, cancel: cancel);
    await _save(tokens);
  }

  Future<void> disconnect() async {
    _cached = null;
    await store.delete(_key);
  }

  /// Passt als [TokenProvider] für den ApiClient.
  Future<String> accessToken({bool forceRefresh = false}) async {
    final current = await _load();
    if (current == null) {
      throw OAuthException('Nicht verbunden – bitte zuerst anmelden', code: 'not_connected');
    }
    if (!forceRefresh && !current.isExpired(_now())) return current.accessToken;
    return (await _refresh(current)).accessToken;
  }

  Future<TokenSet> _refresh(TokenSet current) {
    return _refreshing ??= () async {
      try {
        final next = await oauth.refresh(current);
        await _save(next);
        return next;
      } on OAuthException catch (e) {
        // Refresh-Token ungültig/widerrufen: Verbindung entfernen, damit die
        // UI zur erneuten Anmeldung auffordern kann.
        if (e.code == 'invalid_grant') await disconnect();
        rethrow;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Future<TokenSet?> _load() async {
    if (_cached != null) return _cached;
    final raw = await store.read(_key);
    if (raw == null) return null;
    return _cached = TokenSet.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
  }

  Future<void> _save(TokenSet tokens) async {
    _cached = tokens;
    await store.write(_key, jsonEncode(tokens.toJson()));
  }
}
