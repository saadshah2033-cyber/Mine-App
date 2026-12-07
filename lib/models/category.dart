class Category {
  const Category({this.id, required this.module, required this.name});

  final int? id;
  final String module;
  final String name;

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as int,
        module: m['module'] as String,
        name: m['name'] as String,
      );
}
