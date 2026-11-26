import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/app/secret_backend.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/secrets/encrypted_secret_store.dart';
import 'package:musichub/core/secrets/secret_store.dart';

/// Schlüsselspeicher, den es nicht gibt (Linux ohne Secret-Service).
class _BrokenStore implements SecretStore {
  @override
  Future<String?> read(String key) => throw Exception('org.freedesktop.secrets not provided');
  @override
  Future<void> write(String key, String value) => throw Exception('org.freedesktop.secrets not provided');
  @override
  Future<void> delete(String key) => throw Exception('org.freedesktop.secrets not provided');
}

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  group('EncryptedSecretStore', () {
    test('verschlüsselt, Klartext steht nirgends in der Datenbank', () async {
      final store = await EncryptedSecretStore.create(db, 'geheim123', iterations: 1000);
      await store.write('tidal.tokens', '{"access_token":"AT-123"}');
      expect(await store.read('tidal.tokens'), '{"access_token":"AT-123"}');
      expect(await store.read('fehlt'), isNull);
      final raw = db.raw.select('SELECT key, value FROM meta').map((r) => '${r['key']}=${r['value']}').join('\n');
      expect(raw, isNot(contains('AT-123')));
      expect(raw, isNot(contains('geheim123')));

      // Gleicher Wert zweimal → anderer Geheimtext (zufällige Nonce).
      final first = db.getMeta('secret.tidal.tokens');
      await store.write('tidal.tokens', '{"access_token":"AT-123"}');
      expect(db.getMeta('secret.tidal.tokens'), isNot(first));

      await store.delete('tidal.tokens');
      expect(await store.read('tidal.tokens'), isNull);
    });

    test('Entsperren: richtiges Passwort liest, falsches wird abgelehnt', () async {
      final store = await EncryptedSecretStore.create(db, 'geheim123', iterations: 1000);
      await store.write('lastfm.api_key', 'abc');
      await expectLater(EncryptedSecretStore.unlock(db, 'falsch'), throwsA(isA<WrongPasswordException>()));
      final again = await EncryptedSecretStore.unlock(db, 'geheim123');
      expect(await again.read('lastfm.api_key'), 'abc');
    });

    test('vertauschte Einträge lassen sich nicht entschlüsseln', () async {
      final store = await EncryptedSecretStore.create(db, 'pw', iterations: 1000);
      await store.write('a', 'A');
      db.setMeta('secret.b', db.getMeta('secret.a')!);
      expect(await store.read('b'), isNull);
    });
  });

  group('SecretBackend', () {
    test('System-Speicher funktioniert → wird benutzt', () async {
      final system = MemorySecretStore();
      final backend = SecretBackend(db: db, system: system);
      await backend.init();
      expect(backend.state, SecretState.system);
      expect(backend.needsAttention, isFalse);
      await backend.store.write('x', '1');
      expect(system.values, {'x': '1'}, reason: 'Probe-Eintrag wieder entfernt');
    });

    test('kein Schlüsselspeicher → Passwort einrichten, beim nächsten Start entsperren', () async {
      final backend = SecretBackend(db: db, system: _BrokenStore(), iterations: 1000);
      await backend.init();
      expect(backend.state, SecretState.unavailable);
      expect(backend.needsAttention, isTrue);
      expect(await backend.store.read('tidal.client_id'), isNull);
      expect(() => backend.store.write('x', '1'), throwsStateError);

      await backend.setupPassword('langes-passwort');
      expect(backend.state, SecretState.password);
      await backend.store.write('tidal.client_id', 'cid');

      // Neustart.
      final next = SecretBackend(db: db, system: _BrokenStore());
      await next.init();
      expect(next.state, SecretState.locked);
      expect(await next.store.read('tidal.client_id'), isNull);
      await expectLater(next.unlock('nein'), throwsA(isA<WrongPasswordException>()));
      await next.unlock('langes-passwort');
      expect(await next.store.read('tidal.client_id'), 'cid');

      // Passwort vergessen: Anmeldungen weg, Bibliothek bleibt.
      next.forgetPassword();
      expect(next.state, SecretState.unavailable);
      expect(db.getMeta('secret.tidal.client_id'), isNull);
      expect(db.getMeta('device_id'), isNotNull);
    });

    test('nur für diese Sitzung', () async {
      final backend = SecretBackend(db: db, system: _BrokenStore());
      await backend.init();
      backend.useSessionOnly();
      expect(backend.needsAttention, isFalse);
      await backend.store.write('a', 'b');
      expect(await backend.store.read('a'), 'b');
      expect(db.getMeta('secret.a'), isNull);
    });
  });
}
