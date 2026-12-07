import '../../core/utils/formatters.dart';
import '../../models/transaction.dart';

/// Derived financial figures, all in integer minor units.
class FinanceSummary {
  FinanceSummary._({
    required this.balance,
    required this.totalIncome,
    required this.totalExpenses,
    required this.monthIncome,
    required this.monthExpenses,
    required this.todayExpenses,
    required this.monthByCategory,
  });

  final int balance;
  final int totalIncome;
  final int totalExpenses;
  final int monthIncome;
  final int monthExpenses;
  final int todayExpenses;

  /// Expense category -> amount for [month], sorted descending.
  final List<MapEntry<String, int>> monthByCategory;

  factory FinanceSummary.from(List<MoneyTxn> txns, [DateTime? month]) {
    final now = DateTime.now();
    final m = month ?? now;
    var income = 0, expenses = 0, mIncome = 0, mExpenses = 0, today = 0;
    final byCat = <String, int>{};
    for (final t in txns) {
      final inMonth = Fmt.sameMonth(t.date, m);
      if (t.isIncome) {
        income += t.amountMinor;
        if (inMonth) mIncome += t.amountMinor;
      } else {
        expenses += t.amountMinor;
        if (inMonth) {
          mExpenses += t.amountMinor;
          byCat[t.category] = (byCat[t.category] ?? 0) + t.amountMinor;
        }
        if (Fmt.sameDay(t.date, now)) today += t.amountMinor;
      }
    }
    return FinanceSummary._(
      balance: income - expenses,
      totalIncome: income,
      totalExpenses: expenses,
      monthIncome: mIncome,
      monthExpenses: mExpenses,
      todayExpenses: today,
      monthByCategory: byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
  }
}
