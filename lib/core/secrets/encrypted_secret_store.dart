import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../db/app_database.dart';
import 'secret_store.dart';

class WrongPasswordException implements Exception {
  @override
  String toString() => 'Das Passwort ist falsch.';
}

/// Fallback für Linux ohne Secret-Service (Pflichtenheft Kap. 10): Geheimnisse
/// liegen AES-256-GCM-verschlüsselt in der lokalen Tabelle `meta` (wird nie
/// synchronisiert). Der Schlüssel entsteht per PBKDF2-SHA256 aus einem
/// Passwort, das beim Start eingegeben wird; gespeichert wird es nicht.
class EncryptedSecretStore implements SecretStore {
  EncryptedSecretStore._(this._db, this._key);

  static const _prefix = 'secret.';
  static const saltKey = 'secrets.salt';
  static const checkKey = 'secrets.check';
  static const iterationsKey = 'secrets.iterations';
  static const defaultIterations = 150000;
  static final _aes = AesGcm.with256bits();

  final AppDatabase _db;
  final SecretKey _key;

  /// Ist schon ein Passwort eingerichtet?
  static bool isSetUp(AppDatabase db) => db.getMeta(checkKey) != null;

  /// Richtet ein neues Passwort ein. Vorhandene verschlüsselte Einträge
  /// werden verworfen (sie wären mit dem neuen Schlüssel nicht lesbar).
  static Future<EncryptedSecretStore> create(
    AppDatabase db,
    String password, {
    int iterations = defaultIterations,
  }) async {
    reset(db);
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final key = await _derive(password, salt, iterations);
    db.setMeta(saltKey, base64Encode(salt));
    db.setMeta(iterationsKey, '$iterations');
    final store = EncryptedSecretStore._(db, key);
    db.setMeta(checkKey, await store._encrypt('musichub', 'check'));
    return store;
  }

  /// Entsperrt mit dem Passwort. Wirft [WrongPasswordException].
  static Future<EncryptedSecretStore> unlock(AppDatabase db, String password) async {
    final salt = db.getMeta(saltKey);
    final check = db.getMeta(checkKey);
    if (salt == null || check == null) throw StateError('Kein Passwort eingerichtet');
    final iterations = int.tryParse(db.getMeta(iterationsKey) ?? '') ?? defaultIterations;
    final key = await _derive(password, base64Decode(salt), iterations);
    final store = EncryptedSecretStore._(db, key);
    if (await store._decrypt(check, 'check') != 'musichub') throw WrongPasswordException();
    return store;
  }

  /// Löscht Passwort und alle damit verschlüsselten Einträge.
  static void reset(AppDatabase db) {
    db.raw.execute(
      'DELETE FROM meta WHERE key IN (?, ?, ?) OR key LIKE ?',
      [saltKey, checkKey, iterationsKey, '$_prefix%'],
    );
  }

  static Future<SecretKey> _derive(String password, List<int> salt, int iterations) async {
    // PBKDF2 in reinem Dart dauert spürbar: im Hintergrund-Isolate rechnen.
    final bytes = await Isolate.run(() async {
      final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);
      final key = await kdf.deriveKeyFromPassword(password: password, nonce: salt);
      return key.extractBytes();
    });
    return SecretKey(bytes);
  }

  Future<String> _encrypt(String value, String key) async {
    final box = await _aes.encrypt(utf8.encode(value), secretKey: _key, aad: utf8.encode(key));
    return base64Encode(box.concatenation());
  }

  Future<String?> _decrypt(String stored, String key) async {
    try {
      final box = SecretBox.fromConcatenation(
        base64Decode(stored),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
      return utf8.decode(await _aes.decrypt(box, secretKey: _key, aad: utf8.encode(key)));
    } on SecretBoxAuthenticationError {
      return null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<String?> read(String key) async {
    final stored = _db.getMeta('$_prefix$key');
    return stored == null ? null : _decrypt(stored, key);
  }

  @override
  Future<void> write(String key, String value) async => _db.setMeta('$_prefix$key', await _encrypt(value, key));

  @override
  Future<void> delete(String key) async => _db.raw.execute('DELETE FROM meta WHERE key = ?', ['$_prefix$key']);
}
