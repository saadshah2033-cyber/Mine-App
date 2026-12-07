import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../app/di.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/task.dart';
import 'task_editor_screen.dart';

enum TaskFilter {
  all('All'),
  pending('Pending'),
  today('Due today'),
  overdue('Overdue'),
  completed('Completed');

  const TaskFilter(this.label);
  final String label;

  bool matches(Task t) => switch (this) {
        all => true,
        pending => !t.isCompleted,
        today => t.isDueToday,
        overdue => t.isOverdue,
        completed => t.isCompleted,
      };
}

enum TaskSort {
  deadline('Deadline'),
  priority('Priority'),
  newest('Newest');

  const TaskSort(this.label);
  final String label;
}

Future<void> openTaskEditor(BuildContext context, [Task? task]) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => TaskEditorScreen(task: task)));

Color priorityColor(TaskPriority p, ColorScheme scheme) => switch (p) {
      TaskPriority.low => scheme.outline,
      TaskPriority.medium => AppTheme.primary,
      TaskPriority.high => AppTheme.warning,
      TaskPriority.urgent => AppTheme.expense,
    };

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  TaskFilter _filter = TaskFilter.all;
  TaskSort _sort = TaskSort.deadline;

  List<Task> _apply(List<Task> all) {
    final list = all.where(_filter.matches).toList();
    int deadline(Task a, Task b) {
      if (a.dueDate == null && b.dueDate == null) return b.priority.index - a.priority.index;
      if (a.dueDate == null) return 1;
      if (b.dueDate == null) return -1;
      return a.dueDate!.compareTo(b.dueDate!);
    }

    list.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      return switch (_sort) {
        TaskSort.deadline => deadline(a, b),
        TaskSort.priority => b.priority.index != a.priority.index ? b.priority.index - a.priority.index : deadline(a, b),
        TaskSort.newest => b.createdAt.compareTo(a.createdAt),
      };
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          PopupMenuButton<TaskSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => [for (final s in TaskSort.values) PopupMenuItem(value: s, child: Text('Sort by ${s.label.toLowerCase()}'))],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'tasks-fab',
        tooltip: 'New task',
        onPressed: () => openTaskEditor(context),
        child: const Icon(Icons.add_rounded),
      ),
      body: StoreBuilder<Task>(
        store: AppDeps.tasks,
        builder: (context, all) {
          final pending = all.where((t) => !t.isCompleted).length;
          final overdue = all.where((t) => t.isOverdue).length;
          final today = all.where((t) => t.isDueToday).length;
          final tasks = _apply(all);
          return CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Row(children: [
                  Expanded(child: StatTile(label: 'Pending', value: '$pending', icon: Icons.radio_button_unchecked)),
                  const SizedBox(width: 8),
                  Expanded(child: StatTile(label: 'Due today', value: '$today', icon: Icons.today_rounded, color: AppTheme.warning)),
                  const SizedBox(width: 8),
                  Expanded(child: StatTile(label: 'Overdue', value: '$overdue', icon: Icons.warning_amber_rounded, color: AppTheme.expense)),
                  const SizedBox(width: 8),
                  Expanded(child: StatTile(label: 'Done', value: '${all.length - pending}', icon: Icons.check_circle_rounded, color: AppTheme.income)),
                ]),
              ),
            ),
            SliverToBoxAdapter(
              child: ChoiceChips<TaskFilter>(
                values: TaskFilter.values,
                selected: _filter,
                label: (f) => f.label,
                onSelected: (f) => setState(() => _filter = f),
              ),
            ),
            if (all.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'No tasks yet',
                  message: 'Plan your day and keep track of deadlines.',
                  actionLabel: 'Add a task',
                  onAction: () => openTaskEditor(context),
                ),
              )
            else if (tasks.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(icon: Icons.filter_alt_off_outlined, title: 'Nothing here', message: 'No tasks match this filter.'),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                sliver: SliverList.separated(
                  itemCount: tasks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => TaskTile(task: tasks[i]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class TaskTile extends StatelessWidget {
  const TaskTile({super.key, required this.task});
  final Task task;

  Future<void> _toggle(BuildContext context) async {
    try {
      await AppDeps.tasks.run(() => AppDeps.tasksRepo.save(
            task.copyWith(isCompleted: !task.isCompleted, updatedAt: DateTime.now()),
          ));
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overdue = task.isOverdue;
    final pColor = priorityColor(task.priority, scheme);
    return AppCard(
      onTap: () => openTaskEditor(context, task),
      padding: const EdgeInsets.fromLTRB(4, 8, 14, 8),
      color: overdue ? scheme.errorContainer.withValues(alpha: 0.35) : null,
      child: Row(children: [
        Checkbox(
          value: task.isCompleted,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          onChanged: (_) => _toggle(context),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                color: task.isCompleted ? scheme.onSurfaceVariant : null,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 10, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(task.category, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              if (task.dueDate != null)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.event_rounded, size: 13, color: overdue ? scheme.error : scheme.onSurfaceVariant),
                  const SizedBox(width: 3),
                  Text(
                    overdue ? 'Overdue · ${Fmt.relativeDay(task.dueDate!)}' : Fmt.relativeDay(task.dueDate!),
                    style: TextStyle(fontSize: 12, color: overdue ? scheme.error : scheme.onSurfaceVariant, fontWeight: overdue ? FontWeight.w600 : null),
                  ),
                ]),
            ]),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: pColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
          child: Text(task.priority.label, style: TextStyle(fontSize: 11, color: pColor, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}
