import 'package:material_ui/material_ui.dart';

import '../database/repositories/settings_repository.dart';

/// App preferences backed by the `settings` table.
class SettingsService extends ChangeNotifier {
  SettingsService(this._repo);
  final SettingsRepository _repo;

  static const kTheme = 'theme_mode';
  static const kCurrency = 'currency';
  static const kBudget = 'monthly_budget_minor';
  static const kAppLock = 'app_lock';
  static const kBiometric = 'biometric_enabled';
  static const kAutoLock = 'auto_lock_minutes';
  static const kVaultSalt = 'vault_salt';
  static const kVaultWrappedKey = 'vault_wrapped_key';
  static const kVaultCheck = 'vault_key_check';

  Map<String, String> _values = {};
  Map<String, List<String>> _categories = {};

  ThemeMode get themeMode => ThemeMode.values.firstWhere(
        (m) => m.name == _values[kTheme],
        orElse: () => ThemeMode.system,
      );
  String get currency => _values[kCurrency] ?? 'PKR';
  int get monthlyBudgetMinor => int.tryParse(_values[kBudget] ?? '') ?? 0;
  bool get appLock => _values[kAppLock] == '1';
  bool get biometricEnabled => _values[kBiometric] == '1';
  int get autoLockMinutes => int.tryParse(_values[kAutoLock] ?? '') ?? 5;
  Duration get autoLock => Duration(minutes: autoLockMinutes);
  String? get vaultSalt => _values[kVaultSalt];
  String? get vaultWrappedKey => _values[kVaultWrappedKey];
  String? get vaultCheck => _values[kVaultCheck];

  List<String> categories(String module) => _categories[module] ?? const ['Other'];

  Future<void> load() async {
    _values = await _repo.getAll();
    _categories = await _repo.categories();
    notifyListeners();
  }

  Future<void> _set(String key, String value) async {
    await _repo.set(key, value);
    _values[key] = value;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode m) => _set(kTheme, m.name);
  Future<void> setCurrency(String c) => _set(kCurrency, c);
  Future<void> setMonthlyBudget(int minor) => _set(kBudget, '$minor');
  Future<void> setAppLock(bool v) => _set(kAppLock, v ? '1' : '0');
  Future<void> setBiometric(bool v) => _set(kBiometric, v ? '1' : '0');
  Future<void> setAutoLockMinutes(int m) => _set(kAutoLock, '$m');

  Future<void> setVaultKey({
    required String salt,
    required String wrappedKey,
    String? check,
  }) async {
    await _repo.set(kVaultSalt, salt);
    await _repo.set(kVaultWrappedKey, wrappedKey);
    if (check != null) await _repo.set(kVaultCheck, check);
    await load();
  }
}
