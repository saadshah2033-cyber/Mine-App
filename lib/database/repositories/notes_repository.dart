import '../../models/note.dart';
import 'base_repository.dart';

class NotesRepository extends BaseRepository<Note> {
  @override
  String get table => 'notes';
  @override
  String get defaultOrder => 'is_pinned DESC, updated_at DESC';
  @override
  Note fromMap(Map<String, Object?> map) => Note.fromMap(map);
}
