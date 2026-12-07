import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/transaction.dart';

class TransactionEditorScreen extends StatefulWidget {
  const TransactionEditorScreen({super.key, this.txn, this.initialType = TxnType.expense});

  final MoneyTxn? txn;
  final TxnType initialType;

  @override
  State<TransactionEditorScreen> createState() => _TransactionEditorScreenState();
}

class _TransactionEditorScreenState extends State<TransactionEditorScreen> {
  final _form = GlobalKey<FormState>();
  late TxnType _type = widget.txn?.type ?? widget.initialType;
  late final _amount = TextEditingController(text: widget.txn == null ? '' : Money.toInput(widget.txn!.amountMinor));
  late final _description = TextEditingController(text: widget.txn?.description);
  late String _category = widget.txn?.category ?? _categories.first;
  late DateTime _date = widget.txn?.date ?? DateTime.now();
  bool _saving = false;

  List<String> get _categories => AppDeps.settings.categories(
        _type == TxnType.income ? AppConstants.moduleIncome : AppConstants.moduleExpense,
      );

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  String? _validateAmount(String? v) {
    final minor = Money.parse(v ?? '');
    if (minor == null) return 'Enter a valid amount (up to 2 decimals)';
    if (minor <= 0) return 'Amount must be greater than zero';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final txn = MoneyTxn(
      id: widget.txn?.id,
      type: _type,
      amountMinor: Money.parse(_amount.text)!,
      category: _category,
      description: _description.text.trim(),
      date: _date,
      createdAt: widget.txn?.createdAt ?? DateTime.now(),
    );
    try {
      await AppDeps.transactions.run(() => AppDeps.expensesRepo.save(txn));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context, title: 'Delete transaction?', message: 'This transaction will be permanently deleted.');
    if (!ok || !mounted) return;
    try {
      await AppDeps.transactions.run(() => AppDeps.expensesRepo.delete(widget.txn!.id!));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final currency = AppDeps.settings.currency;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.txn == null ? 'New transaction' : 'Edit transaction'),
        actions: [
          if (widget.txn != null)
            IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<TxnType>(
            segments: const [
              ButtonSegment(value: TxnType.expense, label: Text('Expense'), icon: Icon(Icons.north_east_rounded)),
              ButtonSegment(value: TxnType.income, label: Text('Income'), icon: Icon(Icons.south_west_rounded)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              if (!_categories.contains(_category)) _category = _categories.first;
            }),
          ),
          gap,
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            decoration: InputDecoration(labelText: 'Amount', prefixText: '${AppConstants.currencies[currency] ?? currency} '),
            validator: _validateAmount,
          ),
          gap,
          CategoryDropdown(options: _categories, value: _category, onChanged: (v) => setState(() => _category = v)),
          gap,
          TextFormField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Description (optional)'),
          ),
          AppCard(
            onTap: _pickDate,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(children: [
              const Icon(Icons.event_rounded),
              const SizedBox(width: 12),
              Expanded(child: Text(Fmt.relativeDay(_date))),
              const Text('Change'),
            ]),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('Save transaction')),
        ]),
      ),
    );
  }
}
