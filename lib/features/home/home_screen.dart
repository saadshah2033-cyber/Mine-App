import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../app/di.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/task.dart';
import '../expenses/expenses_screen.dart';
import '../expenses/finance_summary.dart';
import '../notes/notes_screen.dart';
import '../settings/settings_screen.dart';
import '../tasks/tasks_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _go(int tab) => AppDeps.tab.value = tab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LifeVault'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([AppDeps.notes, AppDeps.tasks, AppDeps.transactions, AppDeps.settings, AppDeps.auth]),
        builder: (context, _) {
          final scheme = Theme.of(context).colorScheme;
          final notes = AppDeps.notes.items;
          final tasks = AppDeps.tasks.items;
          final currency = AppDeps.settings.currency;
          final finance = FinanceSummary.from(AppDeps.transactions.items);
          final pending = tasks.where((t) => !t.isCompleted).toList();
          final upcoming = [...pending]..sort(_byDue);
          final now = DateTime.now();

          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            Text(Fmt.longDate(now), style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text('${Fmt.greeting(now)} 👋',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Your life, in one place.', style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.05,
              children: [
                StatTile(label: 'Notes', value: '${notes.length}', icon: Icons.sticky_note_2_outlined),
                StatTile(label: 'Pending tasks', value: '${pending.length}', icon: Icons.radio_button_unchecked, color: AppTheme.warning),
                StatTile(label: 'Completed', value: '${tasks.length - pending.length}', icon: Icons.check_circle_rounded, color: AppTheme.income),
              ],
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: StatTile(label: 'Spent today', value: Money.format(finance.todayExpenses, currency), icon: Icons.today_rounded, color: AppTheme.expense)),
              const SizedBox(width: 8),
              Expanded(child: StatTile(label: 'Spent this month', value: Money.format(finance.monthExpenses, currency), icon: Icons.calendar_month_outlined, color: AppTheme.expense)),
            ]),
            const SectionHeader(title: 'Quick actions'),
            Row(children: [
              _QuickAction(icon: Icons.edit_note_rounded, label: 'Note', onTap: () => openNoteEditor(context)),
              _QuickAction(icon: Icons.add_task_rounded, label: 'Task', onTap: () => openTaskEditor(context)),
              _QuickAction(icon: Icons.receipt_long_outlined, label: 'Expense', onTap: () => openTransactionEditor(context)),
              _QuickAction(icon: Icons.lock_outline_rounded, label: 'Vault', onTap: () => _go(4)),
            ]),
            SectionHeader(title: 'Upcoming tasks', actionLabel: 'See all', onAction: () => _go(2)),
            if (upcoming.isEmpty)
              _hint(context, 'No pending tasks. Enjoy the calm.')
            else
              for (final t in upcoming.take(4))
                Padding(padding: const EdgeInsets.only(bottom: 8), child: TaskTile(task: t)),
            SectionHeader(title: 'Recent notes', actionLabel: 'See all', onAction: () => _go(1)),
            if (notes.isEmpty)
              _hint(context, 'No notes yet.')
            else
              for (final n in ([...notes]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt))).take(3))
                Padding(padding: const EdgeInsets.only(bottom: 8), child: NoteCard(note: n, compact: true)),
            SectionHeader(title: 'Money', actionLabel: 'Details', onAction: () => _go(3)),
            AppCard(
              onTap: () => _go(3),
              child: Column(children: [
                _moneyRow(context, 'Balance', finance.balance, currency, bold: true),
                const Divider(height: 20),
                _moneyRow(context, 'Income this month', finance.monthIncome, currency, color: AppTheme.income),
                const SizedBox(height: 6),
                _moneyRow(context, 'Expenses this month', finance.monthExpenses, currency, color: AppTheme.expense),
              ]),
            ),
            const SectionHeader(title: 'Personal vault'),
            AppCard(
              onTap: () => _go(4),
              child: Row(children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(AppDeps.auth.isUnlocked ? Icons.lock_open_rounded : Icons.lock_rounded, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${AppDeps.vault.items.length} encrypted ${AppDeps.vault.items.length == 1 ? 'entry' : 'entries'}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      !AppDeps.auth.hasPin ? 'Set up a PIN to start' : (AppDeps.auth.isUnlocked ? 'Unlocked' : 'Locked'),
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  static int _byDue(Task a, Task b) {
    if (a.dueDate == null && b.dueDate == null) return b.priority.index - a.priority.index;
    if (a.dueDate == null) return 1;
    if (b.dueDate == null) return -1;
    return a.dueDate!.compareTo(b.dueDate!);
  }

  Widget _hint(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  Widget _moneyRow(BuildContext context, String label, int value, String currency, {Color? color, bool bold = false}) => Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w600 : null))),
        Text(Money.format(value, currency),
            style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w600, color: color, fontSize: bold ? 17 : null)),
      ]);
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}
