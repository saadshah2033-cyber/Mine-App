import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/task.dart';

class TaskEditorScreen extends StatefulWidget {
  const TaskEditorScreen({super.key, this.task});
  final Task? task;

  @override
  State<TaskEditorScreen> createState() => _TaskEditorScreenState();
}

class _TaskEditorScreenState extends State<TaskEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(text: widget.task?.description);
  late String _category = widget.task?.category ?? AppDeps.settings.categories(AppConstants.moduleTask).first;
  late TaskPriority _priority = widget.task?.priority ?? TaskPriority.medium;
  late DateTime? _due = widget.task?.dueDate;
  late bool _completed = widget.task?.isCompleted ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null && mounted) setState(() => _due = Fmt.dateOnly(picked));
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final task = Task(
      id: widget.task?.id,
      title: _title.text.trim(),
      description: _description.text.trim(),
      category: _category,
      priority: _priority,
      dueDate: _due,
      isCompleted: _completed,
      createdAt: widget.task?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      await AppDeps.tasks.run(() => AppDeps.tasksRepo.save(task));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context, title: 'Delete task?', message: '"${widget.task!.title}" will be permanently deleted.');
    if (!ok || !mounted) return;
    try {
      await AppDeps.tasks.run(() => AppDeps.tasksRepo.delete(widget.task!.id!));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'New task' : 'Edit task'),
        actions: [
          if (widget.task != null)
            IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Title is required' : null,
          ),
          gap,
          TextFormField(
            controller: _description,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Description (optional)', alignLabelWithHint: true),
          ),
          gap,
          CategoryDropdown(
            options: AppDeps.settings.categories(AppConstants.moduleTask),
            value: _category,
            onChanged: (v) => setState(() => _category = v),
          ),
          gap,
          Text('Priority', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<TaskPriority>(
            showSelectedIcon: false,
            segments: [for (final p in TaskPriority.values) ButtonSegment(value: p, label: Text(p.label))],
            selected: {_priority},
            onSelectionChanged: (s) => setState(() => _priority = s.first),
          ),
          gap,
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              const Icon(Icons.event_rounded),
              const SizedBox(width: 12),
              Expanded(child: Text(_due == null ? 'No due date' : 'Due ${Fmt.relativeDay(_due!)}')),
              if (_due != null)
                IconButton(tooltip: 'Clear date', onPressed: () => setState(() => _due = null), icon: const Icon(Icons.close_rounded)),
              TextButton(onPressed: _pickDate, child: Text(_due == null ? 'Set' : 'Change')),
            ]),
          ),
          if (widget.task != null) ...[
            gap,
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: const Text('Completed'),
              value: _completed,
              onChanged: (v) => setState(() => _completed = v),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('Save task')),
        ]),
      ),
    );
  }
}
