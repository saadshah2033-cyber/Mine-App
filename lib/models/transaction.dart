import 'db_model.dart';

enum TxnType { income, expense }

/// A financial transaction. Named MoneyTxn to avoid clashing with
/// sqflite's `Transaction`. Amounts are integer minor units.
class MoneyTxn implements DbModel {
  const MoneyTxn({
    this.id,
    required this.type,
    required this.amountMinor,
    required this.category,
    this.description = '',
    required this.date,
    required this.createdAt,
  });

  @override
  final int? id;
  final TxnType type;
  final int amountMinor;
  final String category;
  final String description;
  final DateTime date;
  final DateTime createdAt;

  bool get isIncome => type == TxnType.income;

  /// Positive for income, negative for expense.
  int get signedAmount => isIncome ? amountMinor : -amountMinor;

  @override
  Map<String, Object?> toMap() => {
        'id': id,
        'type': type.name,
        'amount_minor': amountMinor,
        'category': category,
        'description': description,
        'txn_date': date.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory MoneyTxn.fromMap(Map<String, Object?> m) => MoneyTxn(
        id: m['id'] as int,
        type: m['type'] == 'income' ? TxnType.income : TxnType.expense,
        amountMinor: m['amount_minor'] as int,
        category: m['category'] as String,
        description: m['description'] as String? ?? '',
        date: fromMs(m['txn_date']),
        createdAt: fromMs(m['created_at']),
      );
}
