import 'db_model.dart';

class Note implements DbModel {
  const Note({
    this.id,
    required this.title,
    required this.content,
    required this.category,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  final int? id;
  final String title;
  final String content;
  final String category;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    final first = content.trim().split('\n').first;
    return first.isEmpty ? 'Untitled' : first;
  }

  Note copyWith({bool? isPinned, DateTime? updatedAt}) => Note(
        id: id,
        title: title,
        content: content,
        category: category,
        isPinned: isPinned ?? this.isPinned,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'content': content,
        'category': category,
        'is_pinned': isPinned ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory Note.fromMap(Map<String, Object?> m) => Note(
        id: m['id'] as int,
        title: m['title'] as String,
        content: m['content'] as String,
        category: m['category'] as String,
        isPinned: m['is_pinned'] == 1,
        createdAt: fromMs(m['created_at']),
        updatedAt: fromMs(m['updated_at']),
      );
}
