import 'package:flutter_test/flutter_test.dart';
import 'package:lifevault/core/utils/money.dart';
import 'package:lifevault/features/expenses/finance_summary.dart';
import 'package:lifevault/models/note.dart';
import 'package:lifevault/models/task.dart';
import 'package:lifevault/models/transaction.dart';
import 'package:lifevault/services/encryption_service.dart';

void main() {
  group('Money', () {
    test('parses valid amounts into minor units', () {
      expect(Money.parse('1,250.5'), 125050);
      expect(Money.parse('0.1'), 10);
      expect(Money.parse('42'), 4200);
      expect(Money.parse('7.'), 700);
    });

    test('rejects invalid amounts', () {
      for (final v in ['', 'abc', '1.234', '-5', '1e3', '12.3.4']) {
        expect(Money.parse(v), isNull, reason: v);
      }
    });

    test('formats with grouping and currency', () {
      expect(Money.format(123456789, 'PKR'), 'Rs 1,234,567.89');
      expect(Money.format(-500, 'USD'), '-\$ 5.00');
      expect(Money.toInput(125050), '1250.50');
    });
  });

  test('models round-trip through maps', () {
    final now = DateTime.fromMillisecondsSinceEpoch(DateTime.now().millisecondsSinceEpoch);
    final note = Note(id: 1, title: 'T', content: 'C', category: 'Work', isPinned: true, createdAt: now, updatedAt: now);
    final n2 = Note.fromMap(note.toMap());
    expect([n2.title, n2.isPinned, n2.updatedAt], ['T', true, now]);

    final task = Task(id: 2, title: 'X', category: 'Work', priority: TaskPriority.urgent, dueDate: now, createdAt: now, updatedAt: now);
    expect(Task.fromMap(task.toMap()).priority, TaskPriority.urgent);
  });

  test('overdue detection', () {
    final now = DateTime.now();
    final t = Task(title: 'a', category: 'c', dueDate: now.subtract(const Duration(days: 2)), createdAt: now, updatedAt: now);
    expect(t.isOverdue, isTrue);
    expect(t.copyWith(isCompleted: true).isOverdue, isFalse);
  });

  test('finance summary uses integer math', () {
    final now = DateTime.now();
    MoneyTxn tx(TxnType type, int amount, String cat) =>
        MoneyTxn(type: type, amountMinor: amount, category: cat, date: now, createdAt: now);
    final s = FinanceSummary.from([
      tx(TxnType.income, 10000, 'Salary'),
      tx(TxnType.expense, 10, 'Food'),
      tx(TxnType.expense, 20, 'Food'),
      tx(TxnType.expense, 500, 'Bills'),
    ]);
    expect(s.balance, 9470);
    expect(s.todayExpenses, 530);
    expect(s.monthByCategory.first.key, 'Bills');
  });

  group('EncryptionService', () {
    test('encrypts and decrypts; ciphertext differs from plaintext', () async {
      final crypto = EncryptionService()..useKey(List.generate(32, (i) => i));
      final enc = await crypto.encrypt('hunter2');
      expect(enc, isNot(contains('hunter2')));
      expect(await crypto.decrypt(enc), 'hunter2');
      expect(await crypto.encrypt('hunter2'), isNot(enc)); // random nonce
    });

    test('wrapped key opens only with the right PIN', () async {
      final crypto = EncryptionService();
      final dek = crypto.randomBytes(32);
      final salt = crypto.randomBytes(16);
      final wrapped = await crypto.wrapKey(dek, '1234', salt);
      expect(await crypto.unwrapKey(wrapped, '1234', salt), dek);
      expect(() => crypto.unwrapKey(wrapped, '9999', salt), throwsA(anything));
    });

    test('locked service refuses to encrypt', () {
      expect(() => EncryptionService().encrypt('x'), throwsA(anything));
    });
  });
}
