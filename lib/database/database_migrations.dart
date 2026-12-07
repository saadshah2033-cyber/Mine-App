import 'package:sqflite/sqflite.dart';

import '../core/constants/app_constants.dart';

/// Schema definition and versioned migrations.
///
/// Version history:
///  1 - prototype: notes(content), tasks(title, is_completed)
///  2 - full LifeVault schema
class DatabaseMigrations {
  DatabaseMigrations._();

  static const latestVersion = 2;

  /// Tables included in backups, in insertion order.
  static const tables = [
    'categories',
    'settings',
    'notes',
    'tasks',
    'transactions',
    'vault_entries',
  ];

  static Future<void> onCreate(Database db, int version) async {
    await _createSchemaV2(db);
    await seedCategories(db);
  }

  static Future<void> onUpgrade(Database db, int from, int to) async {
    if (from < 2) await _migrateV1ToV2(db);
  }

  static Future<void> _createSchemaV2(DatabaseExecutor db) async {
    const statements = [
      '''CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL DEFAULT '',
        content TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'General',
        is_pinned INTEGER NOT NULL DEFAULT 0 CHECK (is_pinned IN (0, 1)),
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL)''',
      'CREATE INDEX idx_notes_title ON notes(title)',
      'CREATE INDEX idx_notes_updated ON notes(updated_at)',
      '''CREATE TABLE tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL CHECK (length(title) > 0),
        description TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'Personal',
        priority INTEGER NOT NULL DEFAULT 1 CHECK (priority BETWEEN 0 AND 3),
        due_date INTEGER,
        is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL)''',
      'CREATE INDEX idx_tasks_title ON tasks(title)',
      'CREATE INDEX idx_tasks_due ON tasks(is_completed, due_date)',
      '''CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
        amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
        category TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        txn_date INTEGER NOT NULL,
        created_at INTEGER NOT NULL)''',
      'CREATE INDEX idx_txn_date ON transactions(txn_date)',
      'CREATE INDEX idx_txn_type ON transactions(type, category)',
      '''CREATE TABLE vault_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL CHECK (length(title) > 0),
        category TEXT NOT NULL,
        username_enc TEXT NOT NULL,
        password_enc TEXT NOT NULL,
        website_enc TEXT NOT NULL,
        notes_enc TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL)''',
      'CREATE INDEX idx_vault_title ON vault_entries(title)',
      '''CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        module TEXT NOT NULL,
        name TEXT NOT NULL,
        UNIQUE (module, name))''',
      '''CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL)''',
    ];
    for (final s in statements) {
      await db.execute(s);
    }
  }

  static Future<void> seedCategories(DatabaseExecutor db) async {
    final batch = db.batch();
    AppConstants.defaultCategories.forEach((module, names) {
      for (final name in names) {
        batch.insert('categories', {'module': module, 'name': name},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
    await batch.commit(noResult: true);
  }

  /// Preserves prototype notes and tasks while upgrading the schema.
  static Future<void> _migrateV1ToV2(Database db) async {
    final oldNotes = await db.query('notes');
    final oldTasks = await db.query('tasks');
    await db.execute('DROP TABLE IF EXISTS notes');
    await db.execute('DROP TABLE IF EXISTS tasks');
    await _createSchemaV2(db);
    await seedCategories(db);

    int ms(Object? iso) =>
        (DateTime.tryParse(iso?.toString() ?? '') ?? DateTime.now())
            .millisecondsSinceEpoch;

    for (final n in oldNotes) {
      final content = (n['content'] as String?) ?? '';
      final firstLine = content.trim().split('\n').first;
      final t = ms(n['created_at']);
      await db.insert('notes', {
        'title': firstLine.length > 60 ? firstLine.substring(0, 60) : firstLine,
        'content': content,
        'category': 'General',
        'is_pinned': 0,
        'created_at': t,
        'updated_at': t,
      });
    }
    for (final task in oldTasks) {
      final title = (task['title'] as String?)?.trim() ?? '';
      if (title.isEmpty) continue;
      final t = ms(task['created_at']);
      await db.insert('tasks', {
        'title': title,
        'category': 'Personal',
        'priority': 1,
        'is_completed': task['is_completed'] == 1 ? 1 : 0,
        'created_at': t,
        'updated_at': t,
      });
    }
  }
}
