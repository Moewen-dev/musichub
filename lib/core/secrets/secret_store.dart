/// Speicher für Geheimnisse (Tokens). Die Flutter-Implementierung nutzt den
/// Schlüsselspeicher des Betriebssystems, siehe
/// `lib/platform/secure_secret_store.dart`.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Nur im Arbeitsspeicher – für Tests.
class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
