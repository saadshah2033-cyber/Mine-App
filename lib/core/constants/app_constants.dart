/// App-wide constants: names, default categories, currencies, options.
class AppConstants {
  AppConstants._();

  static const appName = 'Mine';

  /// Identifier written into backup files. Kept as the original name so
  /// backups made before the rename still restore.
  static const backupId = 'LifeVault';
  static const version = '1.0.0';

  // Category modules (values of categories.module).
  static const moduleNote = 'note';
  static const moduleTask = 'task';
  static const moduleExpense = 'expense';
  static const moduleIncome = 'income';
  static const moduleVault = 'vault';

  static const defaultCategories = <String, List<String>>{
    moduleNote: ['General', 'Personal', 'Work', 'Ideas', 'Study'],
    moduleTask: ['Personal', 'Work', 'Shopping', 'Health', 'Study', 'Other'],
    moduleExpense: [
      'Food',
      'Transport',
      'Shopping',
      'Education',
      'Entertainment',
      'Health',
      'Bills',
      'Other',
    ],
    moduleIncome: ['Salary', 'Freelancing', 'Business', 'Gifts', 'Other'],
    moduleVault: [
      'Personal information',
      'Login credentials',
      'Website accounts',
      'Wi-Fi passwords',
      'Bank information',
      'Important documents',
      'Secure notes',
      'Other',
    ],
  };

  /// Currency code -> display symbol.
  static const currencies = <String, String>{
    'PKR': 'Rs',
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'INR': '₹',
    'AED': 'AED',
    'SAR': 'SAR',
  };

  /// Vault auto-lock options in minutes.
  static const autoLockOptions = [1, 5, 15, 30];

  static const pinMinLength = 4;
  static const pinMaxLength = 8;
}
