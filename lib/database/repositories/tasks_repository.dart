import '../../models/task.dart';
import 'base_repository.dart';

class TasksRepository extends BaseRepository<Task> {
  @override
  String get table => 'tasks';
  @override
  String get defaultOrder => 'is_completed ASC, due_date IS NULL, due_date ASC, priority DESC';
  @override
  Task fromMap(Map<String, Object?> map) => Task.fromMap(map);
}
