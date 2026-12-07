import '../core/utils/formatters.dart';
import 'db_model.dart';

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High'),
  urgent('Urgent');

  const TaskPriority(this.label);
  final String label;
}

class Task implements DbModel {
  const Task({
    this.id,
    required this.title,
    this.description = '',
    required this.category,
    this.priority = TaskPriority.medium,
    this.dueDate,
    this.isCompleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  final int? id;
  final String title;
  final String description;
  final String category;
  final TaskPriority priority;
  final DateTime? dueDate;
  final bool isCompleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOverdue =>
      !isCompleted &&
      dueDate != null &&
      Fmt.dateOnly(dueDate!).isBefore(Fmt.dateOnly(DateTime.now()));

  bool get isDueToday =>
      !isCompleted && dueDate != null && Fmt.sameDay(dueDate!, DateTime.now());

  Task copyWith({bool? isCompleted, DateTime? updatedAt}) => Task(
        id: id,
        title: title,
        description: description,
        category: category,
        priority: priority,
        dueDate: dueDate,
        isCompleted: isCompleted ?? this.isCompleted,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category,
        'priority': priority.index,
        'due_date': dueDate?.millisecondsSinceEpoch,
        'is_completed': isCompleted ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory Task.fromMap(Map<String, Object?> m) => Task(
        id: m['id'] as int,
        title: m['title'] as String,
        description: m['description'] as String? ?? '',
        category: m['category'] as String,
        priority: TaskPriority.values[(m['priority'] as int).clamp(0, 3)],
        dueDate: fromMsOrNull(m['due_date']),
        isCompleted: m['is_completed'] == 1,
        createdAt: fromMs(m['created_at']),
        updatedAt: fromMs(m['updated_at']),
      );
}
