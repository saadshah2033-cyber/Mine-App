import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import 'encryption_service.dart';
import 'settings_service.dart';

/// PIN / biometric authentication, vault key lifecycle and auto-lock.
class AuthenticationService extends ChangeNotifier {
  AuthenticationService(this._settings, this._crypto);

  final SettingsService _settings;
  final EncryptionService _crypto;
  final _localAuth = LocalAuthentication();
  final _secure = const FlutterSecureStorage();

  static const _dekStorageKey = 'lifevault_vault_key';
  static const _checkText = 'lifevault-key-check';
  static const _recentAuthWindow = Duration(seconds: 60);
  static const _maxAttempts = 5;

  bool biometricAvailable = false;
  bool appLocked = false;

  DateTime _lastActivity = DateTime.now();
  DateTime? _lastAuth;
  DateTime? _pausedAt;
  DateTime? _lockoutUntil;
  int _failedAttempts = 0;
  Timer? _idleTimer;

  bool get hasPin => _settings.vaultWrappedKey != null && _settings.vaultSalt != null;
  bool get isUnlocked => _crypto.isUnlocked;
  bool get canUseBiometric => biometricAvailable && _settings.biometricEnabled;
  bool get recentlyAuthenticated =>
      isUnlocked &&
      _lastAuth != null &&
      DateTime.now().difference(_lastAuth!) < _recentAuthWindow;

  Future<void> init() async {
    try {
      biometricAvailable = await _localAuth.isDeviceSupported() &&
          await _localAuth.canCheckBiometrics &&
          (await _localAuth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      biometricAvailable = false;
    }
    appLocked = _settings.appLock && hasPin;
    _idleTimer ??= Timer.periodic(const Duration(seconds: 15), (_) => _checkIdle());
  }

  // ---- Activity & auto-lock ------------------------------------------------

  void touch() => _lastActivity = DateTime.now();

  void _checkIdle() {
    if (isUnlocked && DateTime.now().difference(_lastActivity) >= _settings.autoLock) {
      lock();
    }
  }

  void onPaused() => _pausedAt = DateTime.now();

  void onResumed() {
    final paused = _pausedAt;
    _pausedAt = null;
    if (paused != null && DateTime.now().difference(paused) >= _settings.autoLock) {
      lock();
    } else {
      _checkIdle();
    }
  }

  /// Clears the key from memory and (if enabled) locks the whole app.
  void lock() {
    _crypto.clear();
    _lastAuth = null;
    appLocked = _settings.appLock && hasPin;
    notifyListeners();
  }

  void _onAuthenticated() {
    _lastAuth = DateTime.now();
    touch();
    appLocked = false;
    _failedAttempts = 0;
    notifyListeners();
  }

  // ---- PIN -----------------------------------------------------------------

  static String? validatePin(String pin) {
    if (!RegExp(r'^\d+$').hasMatch(pin)) return 'PIN must contain digits only';
    if (pin.length < AppConstants.pinMinLength || pin.length > AppConstants.pinMaxLength) {
      return 'PIN must be ${AppConstants.pinMinLength}-${AppConstants.pinMaxLength} digits';
    }
    return null;
  }

  /// Creates the vault key protected by [pin].
  Future<void> setupPin(String pin) async {
    final dek = _crypto.randomBytes(32);
    final salt = _crypto.randomBytes(16);
    await _settings.setVaultKey(
      salt: base64Encode(salt),
      wrappedKey: await _crypto.wrapKey(dek, pin, salt),
      check: await _crypto.encryptWith(dek, _checkText),
    );
    _crypto.useKey(dek);
    _onAuthenticated();
  }

  /// Returns null on success, otherwise an error message.
  Future<String?> unlockWithPin(String pin) async {
    final until = _lockoutUntil;
    if (until != null && DateTime.now().isBefore(until)) {
      final s = until.difference(DateTime.now()).inSeconds + 1;
      return 'Too many attempts. Try again in ${s}s.';
    }
    if (!hasPin) return 'No PIN has been set.';
    try {
      final dek = await _crypto.unwrapKey(
        _settings.vaultWrappedKey!,
        pin,
        base64Decode(_settings.vaultSalt!),
      );
      _crypto.useKey(dek);
      if (_settings.biometricEnabled) await _storeKeyForBiometrics(dek);
      _onAuthenticated();
      return null;
    } catch (_) {
      _failedAttempts++;
      if (_failedAttempts >= _maxAttempts) {
        _failedAttempts = 0;
        _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
        return 'Too many attempts. Try again in 30s.';
      }
      return 'Incorrect PIN (${_maxAttempts - _failedAttempts} attempts left)';
    }
  }

  /// Re-wraps the same data key with a new PIN. Returns an error or null.
  Future<String?> changePin(String oldPin, String newPin) async {
    final error = await unlockWithPin(oldPin);
    if (error != null) return error;
    final salt = _crypto.randomBytes(16);
    await _settings.setVaultKey(
      salt: base64Encode(salt),
      wrappedKey: await _crypto.wrapKey(_crypto.keyBytes, newPin, salt),
    );
    return null;
  }

  // ---- Biometrics ----------------------------------------------------------

  Future<bool> _biometricPrompt(String reason) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _storeKeyForBiometrics(List<int> dek) async {
    try {
      await _secure.write(key: _dekStorageKey, value: base64Encode(dek));
    } catch (_) {
      // Secure storage unavailable; PIN unlock still works.
    }
  }

  /// Returns null on success, otherwise an error message.
  Future<String?> unlockWithBiometric() async {
    if (!canUseBiometric) return 'Biometric unlock is not enabled.';
    if (!await _biometricPrompt('Unlock LifeVault')) return 'Biometric authentication failed.';
    try {
      final stored = await _secure.read(key: _dekStorageKey);
      final check = _settings.vaultCheck;
      if (stored == null || check == null) return 'Please unlock with your PIN.';
      final dek = base64Decode(stored);
      if (await _crypto.decryptWith(dek, check) != _checkText) {
        return 'Please unlock with your PIN.';
      }
      _crypto.useKey(dek);
      _onAuthenticated();
      return null;
    } catch (_) {
      return 'Please unlock with your PIN.';
    }
  }

  /// Enables/disables biometric unlock. Requires an unlocked vault to enable.
  Future<String?> setBiometric(bool enable) async {
    if (!enable) {
      await _settings.setBiometric(false);
      await _secure.delete(key: _dekStorageKey).catchError((_) {});
      notifyListeners();
      return null;
    }
    if (!biometricAvailable) return 'Biometrics are not available on this device.';
    if (!isUnlocked) return 'Unlock with your PIN first.';
    if (!await _biometricPrompt('Confirm to enable biometric unlock')) {
      return 'Biometric authentication failed.';
    }
    await _storeKeyForBiometrics(_crypto.keyBytes);
    await _settings.setBiometric(true);
    notifyListeners();
    return null;
  }

  /// Called after restore / clear: stored keys may no longer match.
  Future<void> resetAfterDataChange() async {
    await _secure.delete(key: _dekStorageKey).catchError((_) {});
    if (_settings.biometricEnabled && !hasPin) await _settings.setBiometric(false);
    _failedAttempts = 0;
    _lockoutUntil = null;
    lock();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    super.dispose();
  }
}
