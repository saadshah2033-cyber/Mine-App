import '../constants/app_constants.dart';

/// Money is stored as integer minor units (e.g. paisa / cents) to avoid
/// floating-point precision errors.
class Money {
  Money._();

  static final _pattern = RegExp(r'^\d{1,12}(\.\d{0,2})?$');

  /// Parses user input such as "1,250.5" into minor units (125050).
  /// Returns null when the input is not a valid non-negative amount.
  static int? parse(String input) {
    final s = input.trim().replaceAll(',', '');
    if (!_pattern.hasMatch(s)) return null;
    final parts = s.split('.');
    final whole = int.parse(parts[0]);
    final frac = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    return whole * 100 + int.parse(frac);
  }

  /// Formats minor units, e.g. 125050 -> "Rs 1,250.50".
  static String format(int minor, String currency) {
    final symbol = AppConstants.currencies[currency] ?? currency;
    final negative = minor < 0;
    final abs = minor.abs();
    final whole = (abs ~/ 100).toString();
    final cents = (abs % 100).toString().padLeft(2, '0');
    final grouped = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '${negative ? '-' : ''}$symbol $grouped.$cents';
  }

  /// Minor units to an editable string, e.g. 125050 -> "1250.50".
  static String toInput(int minor) =>
      '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';
}
