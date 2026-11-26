import 'package:flutter/foundation.dart';

import '../core/db/app_database.dart';
import '../core/log/app_logger.dart';
import '../core/secrets/encrypted_secret_store.dart';
import '../core/secrets/secret_store.dart';

/// Wo die Geheimnisse (Tokens, Client-IDs, API-Keys) gerade liegen.
enum SecretState {
  /// Schlüsselspeicher des Betriebssystems (Normalfall).
  system,

  /// Passwort-verschlüsselt in der Datenbank, entsperrt.
  password,

  /// Passwort eingerichtet, aber noch nicht eingegeben.
  locked,

  /// Kein Schlüsselspeicher gefunden und noch nichts gewählt.
  unavailable,

  /// Nur im Arbeitsspeicher, geht beim Beenden verloren.
  session,
}

/// Wählt den Speicher für Geheimnisse und schaltet ihn zur Laufzeit um
/// (Linux ohne Secret-Service → Passwort-Fallback, Pflichtenheft Kap. 10).
///
/// [store] bleibt immer dasselbe Objekt; die Dienste merken vom Umschalten
/// nichts. Solange nichts entsperrt ist, liefert er `null`.
class SecretBackend extends ChangeNotifier {
  SecretBackend({
    required this.db,
    required this.system,
    AppLogger? logger,
    this.iterations = EncryptedSecretStore.defaultIterations,
  }) : _logger = logger ?? AppLogger.silent;

  static const modeKey = 'secrets.mode';

  final AppDatabase db;
  final SecretStore system;
  final AppLogger _logger;
  final int iterations;
  late final store = _SwitchableSecretStore();

  SecretState _state = SecretState.system;
  SecretState get state => _state;

  /// Muss die Oberfläche vor dem Start etwas fragen?
  bool get needsAttention => _state == SecretState.locked || _state == SecretState.unavailable;

  bool get usesPassword => db.getMeta(modeKey) == 'password';

  Future<void> init() async {
    if (usesPassword && EncryptedSecretStore.isSetUp(db)) {
      _set(SecretState.locked, null);
      return;
    }
    if (await _probe()) {
      _set(SecretState.system, system);
    } else {
      _logger.warning('secrets', 'Kein Schlüsselspeicher des Systems verfügbar');
      _set(SecretState.unavailable, null);
    }
  }

  Future<bool> _probe() async {
    const key = 'musichub.probe';
    try {
      await system.write(key, 'ok');
      final ok = await system.read(key) == 'ok';
      await system.delete(key);
      return ok;
    } on Object catch (e) {
      _logger.warning('secrets', 'Schlüsselspeicher-Test fehlgeschlagen', e);
      return false;
    }
  }

  /// Richtet das Passwort ein (oder ersetzt es; alte Anmeldungen gehen
  /// dabei verloren).
  Future<void> setupPassword(String password) async {
    final encrypted = await EncryptedSecretStore.create(db, password, iterations: iterations);
    db.setMeta(modeKey, 'password');
    _logger.info('secrets', 'Passwort-Speicher eingerichtet');
    _set(SecretState.password, encrypted);
  }

  /// Wirft [WrongPasswordException].
  Future<void> unlock(String password) async {
    final encrypted = await EncryptedSecretStore.unlock(db, password);
    _set(SecretState.password, encrypted);
  }

  /// Passwort vergessen: verschlüsselte Anmeldungen verwerfen.
  void forgetPassword() {
    EncryptedSecretStore.reset(db);
    db.raw.execute('DELETE FROM meta WHERE key = ?', [modeKey]);
    _logger.info('secrets', 'Passwort-Speicher zurückgesetzt');
    _set(SecretState.unavailable, null);
  }

  /// Schlüsselspeicher des Systems ohne Test benutzen (Tests).
  void useSystemStore() => _set(SecretState.system, system);

  /// Ohne Speicher weiter: Anmeldungen gelten nur bis zum Beenden.
  void useSessionOnly() => _set(SecretState.session, MemorySecretStore());

  void _set(SecretState state, SecretStore? delegate) {
    _state = state;
    store._delegate = delegate;
    notifyListeners();
  }
}

class _SwitchableSecretStore implements SecretStore {
  SecretStore? _delegate;

  @override
  Future<String?> read(String key) async => _delegate?.read(key);

  @override
  Future<void> write(String key, String value) async {
    final d = _delegate;
    if (d == null) throw StateError('Der Speicher für Anmeldungen ist gesperrt.');
    await d.write(key, value);
  }

  @override
  Future<void> delete(String key) async => _delegate?.delete(key);
}
