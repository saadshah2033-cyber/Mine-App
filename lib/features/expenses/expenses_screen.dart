import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../app/di.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/transaction.dart';
import 'finance_summary.dart';
import 'transaction_editor_screen.dart';

enum TxnFilter {
  all('All'),
  expense('Expenses'),
  income('Income');

  const TxnFilter(this.label);
  final String label;
}

enum TxnPeriod {
  month('This month'),
  today('Today'),
  all('All time');

  const TxnPeriod(this.label);
  final String label;
}

Future<void> openTransactionEditor(BuildContext context, {MoneyTxn? txn, TxnType type = TxnType.expense}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionEditorScreen(txn: txn, initialType: type)));

/// Prompts for the monthly budget and saves it.
Future<void> editBudget(BuildContext context) async {
  final settings = AppDeps.settings;
  final result = await showDialog<int>(
    context: context,
    builder: (_) => _BudgetDialog(initialMinor: settings.monthlyBudgetMinor, currency: settings.currency),
  );
  if (result != null) await settings.setMonthlyBudget(result);
}

/// Owns its controller so it is disposed only after the dialog's exit
/// animation finishes (disposing it earlier crashes the closing dialog).
class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.initialMinor, required this.currency});
  final int initialMinor;
  final String currency;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final _controller = TextEditingController(
    text: widget.initialMinor > 0 ? Money.toInput(widget.initialMinor) : '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    final v = text.isEmpty ? 0 : Money.parse(text);
    if (v == null) {
      setState(() => _error = 'Enter a valid amount');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Monthly budget'),
        content: TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            prefixText: '${widget.currency} ',
            hintText: '0 to disable',
            errorText: _error,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      );
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  TxnFilter _filter = TxnFilter.all;
  TxnPeriod _period = TxnPeriod.month;

  bool _matches(MoneyTxn t) {
    final now = DateTime.now();
    final typeOk = switch (_filter) {
      TxnFilter.all => true,
      TxnFilter.expense => !t.isIncome,
      TxnFilter.income => t.isIncome,
    };
    final periodOk = switch (_period) {
      TxnPeriod.month => Fmt.sameMonth(t.date, now),
      TxnPeriod.today => Fmt.sameDay(t.date, now),
      TxnPeriod.all => true,
    };
    return typeOk && periodOk;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          PopupMenuButton<TxnPeriod>(
            tooltip: 'Period',
            icon: const Icon(Icons.calendar_month_outlined),
            initialValue: _period,
            onSelected: (p) => setState(() => _period = p),
            itemBuilder: (_) => [for (final p in TxnPeriod.values) PopupMenuItem(value: p, child: Text(p.label))],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'expenses-fab',
        onPressed: () => openTransactionEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: ListenableBuilder(
        listenable: AppDeps.settings,
        builder: (context, _) => StoreBuilder<MoneyTxn>(
          store: AppDeps.transactions,
          builder: (context, all) {
            final currency = AppDeps.settings.currency;
            final s = FinanceSummary.from(all);
            final list = all.where(_matches).toList();
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
              _BalanceCard(summary: s, currency: currency),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: StatTile(label: 'Spent today', value: Money.format(s.todayExpenses, currency), icon: Icons.today_rounded, color: AppTheme.expense)),
                const SizedBox(width: 10),
                Expanded(child: StatTile(label: 'Total expenses', value: Money.format(s.totalExpenses, currency), icon: Icons.trending_down_rounded, color: AppTheme.expense)),
              ]),
              const SizedBox(height: 10),
              _BudgetCard(spent: s.monthExpenses, currency: currency),
              if (s.monthByCategory.isNotEmpty) ...[
                const SectionHeader(title: 'Spending by category'),
                _CategoryBreakdown(summary: s, currency: currency),
              ],
              SectionHeader(title: 'Transactions · ${_period.label}'),
              SegmentedButton<TxnFilter>(
                showSelectedIcon: false,
                segments: [for (final f in TxnFilter.values) ButtonSegment(value: f, label: Text(f.label))],
                selected: {_filter},
                onSelectionChanged: (v) => setState(() => _filter = v.first),
              ),
              const SizedBox(height: 10),
              if (all.isEmpty)
                EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'No transactions yet',
                  message: 'Record income and expenses to see your balance.',
                  actionLabel: 'Record an expense',
                  onAction: () => openTransactionEditor(context),
                )
              else if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('No transactions for this filter.')),
                )
              else
                for (final t in list)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: TransactionTile(txn: t, currency: currency)),
            ]);
          },
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary, required this.currency});
  final FinanceSummary summary;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = scheme.onPrimary;
    return Card(
      color: scheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Total balance', style: TextStyle(color: on.withValues(alpha: 0.8))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(Money.format(summary.balance, currency),
                style: TextStyle(color: on, fontSize: 28, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _mini('Income · ${Fmt.month(DateTime.now())}', summary.monthIncome, Icons.south_west_rounded, on)),
            Expanded(child: _mini('Expenses · ${Fmt.month(DateTime.now())}', summary.monthExpenses, Icons.north_east_rounded, on)),
          ]),
        ]),
      ),
    );
  }

  Widget _mini(String label, int value, IconData icon, Color on) => Row(children: [
        Icon(icon, color: on, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: on.withValues(alpha: 0.8), fontSize: 11)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(Money.format(value, currency), style: TextStyle(color: on, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ]);
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.spent, required this.currency});
  final int spent;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final budget = AppDeps.settings.monthlyBudgetMinor;
    final scheme = Theme.of(context).colorScheme;
    if (budget <= 0) {
      return AppCard(
        onTap: () => editBudget(context),
        child: Row(children: [
          Icon(Icons.savings_outlined, color: scheme.primary),
          const SizedBox(width: 12),
          const Expanded(child: Text('Set a monthly budget to track what remains')),
          const Icon(Icons.chevron_right_rounded),
        ]),
      );
    }
    final remaining = budget - spent;
    final ratio = (spent / budget).clamp(0.0, 1.0);
    final over = remaining < 0;
    return AppCard(
      onTap: () => editBudget(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Remaining budget', style: TextStyle(fontWeight: FontWeight.w600))),
          Text(Money.format(remaining, currency),
              style: TextStyle(fontWeight: FontWeight.w700, color: over ? AppTheme.expense : AppTheme.income)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            color: over ? AppTheme.expense : scheme.primary,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 6),
        Text('${Money.format(spent, currency)} of ${Money.format(budget, currency)} spent this month',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
      ]),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.summary, required this.currency});
  final FinanceSummary summary;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = summary.monthExpenses;
    return AppCard(
      child: Column(children: [
        for (final e in summary.monthByCategory)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(e.key)),
                Text('${Money.format(e.value, currency)}  ·  ${(e.value * 100 / total).round()}%',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: e.value / total,
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.txn, required this.currency});
  final MoneyTxn txn;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = txn.isIncome ? AppTheme.income : AppTheme.expense;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: () => openTransactionEditor(context, txn: txn),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(txn.isIncome ? Icons.south_west_rounded : Icons.north_east_rounded, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(txn.description.isEmpty ? txn.category : txn.description,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${txn.category} · ${Fmt.relativeDay(txn.date)}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ]),
        ),
        Text('${txn.isIncome ? '+' : '-'}${Money.format(txn.amountMinor, currency)}',
            style: TextStyle(fontWeight: FontWeight.w700, color: color)),
      ]),
    );
  }
}
