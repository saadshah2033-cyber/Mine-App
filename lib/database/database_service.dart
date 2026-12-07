import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../core/errors/app_exception.dart';
import 'database_migrations.dart';

/// Owns the single SQLite connection.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static const fileName = 'lifevault.db';

  Database? _db;

  Database get db =>
      _db ?? (throw const AppException('Database is not available.'));

  Future<void> init() async {
    if (_db != null) return;
    try {
      final path = join(await getDatabasesPath(), fileName);
      _db = await openDatabase(
        path,
        version: DatabaseMigrations.latestVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: DatabaseMigrations.onCreate,
        onUpgrade: DatabaseMigrations.onUpgrade,
      );
    } catch (_) {
      throw const AppException('Could not open the local database.');
    }
  }

  /// Deletes every record and restores default categories.
  Future<void> clearAll() async {
    await db.transaction((txn) async {
      for (final t in DatabaseMigrations.tables) {
        await txn.delete(t);
      }
      await DatabaseMigrations.seedCategories(txn);
    });
  }
}
