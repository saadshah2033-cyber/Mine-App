import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../core/errors/app_exception.dart';

/// AES-256-GCM encryption for vault data.
///
/// Key hierarchy:
///  - A random 256-bit data key (DEK) encrypts vault fields.
///  - The DEK is stored only "wrapped" (encrypted) with a key derived from
///    the user's PIN via PBKDF2-HMAC-SHA256, so backups stay encrypted and
///    restorable with the PIN.
///  - For biometric unlock, the DEK is additionally kept in Android
///    Keystore-backed secure storage (see AuthenticationService).
class EncryptionService {
  static const pbkdf2Iterations = 100000;

  final _aes = AesGcm.with256bits();
  List<int>? _key;

  bool get isUnlocked => _key != null;

  /// Copy of the active key, for secure-storage persistence only.
  List<int> get keyBytes => List.of(_requireKey());

  void useKey(List<int> key) => _key = List.unmodifiable(key);

  void clear() => _key = null;

  List<int> randomBytes(int length) {
    final r = Random.secure();
    return List.generate(length, (_) => r.nextInt(256));
  }

  Future<String> encrypt(String plain) => encryptWith(_requireKey(), plain);

  Future<String> decrypt(String data) => decryptWith(_requireKey(), data);

  Future<String> encryptWith(List<int> key, String plain) async =>
      _seal(key, utf8.encode(plain));

  Future<String> decryptWith(List<int> key, String data) async =>
      utf8.decode(await _open(key, data));

  /// Encrypts [dek] with a key derived from [pin].
  Future<String> wrapKey(List<int> dek, String pin, List<int> salt) async =>
      _seal(await _deriveKek(pin, salt), dek);

  /// Throws [SecretBoxAuthenticationError] when the PIN is wrong.
  Future<List<int>> unwrapKey(String wrapped, String pin, List<int> salt) async =>
      _open(await _deriveKek(pin, salt), wrapped);

  List<int> _requireKey() =>
      _key ?? (throw const AppException('The vault is locked.'));

  Future<String> _seal(List<int> key, List<int> bytes) async {
    final box = await _aes.encrypt(bytes, secretKey: SecretKey(key));
    return base64Encode(box.concatenation());
  }

  Future<List<int>> _open(List<int> key, String data) {
    final box = SecretBox.fromConcatenation(
      base64Decode(data),
      nonceLength: _aes.nonceLength,
      macLength: _aes.macAlgorithm.macLength,
    );
    return _aes.decrypt(box, secretKey: SecretKey(key));
  }

  /// PBKDF2 runs on a background isolate so the UI stays responsive.
  static Future<List<int>> _deriveKek(String pin, List<int> salt) =>
      Isolate.run(() async {
        final kdf = Pbkdf2(
          macAlgorithm: Hmac.sha256(),
          iterations: pbkdf2Iterations,
          bits: 256,
        );
        final key = await kdf.deriveKeyFromPassword(password: pin, nonce: salt);
        return key.extractBytes();
      });
}
