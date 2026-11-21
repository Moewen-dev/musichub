import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/secrets/secret_store.dart';

/// Speichert Geheimnisse im Schlüsselspeicher des Betriebssystems
/// (Windows: DPAPI, Linux: libsecret, Android: Keystore).
///
/// TODO(M8): Fallback für Linux-Systeme ohne Secret-Service
/// (Passwort-verschlüsselt in der Datenbank), siehe Pflichtenheft Kap. 10.
class SecureSecretStore implements SecretStore {
  SecureSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
