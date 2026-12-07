import 'package:sqflite/sqflite.dart';

import '../../core/errors/app_exception.dart';
import '../../models/db_model.dart';
import '../database_service.dart';

/// Shared CRUD for single-table repositories.
abstract class BaseRepository<T extends DbModel> {
  String get table;
  String get defaultOrder;
  T fromMap(Map<String, Object?> map);

  Database get db => DatabaseService.instance.db;

  Future<List<T>> getAll() async {
    try {
      final rows = await db.query(table, orderBy: defaultOrder);
      return rows.map(fromMap).toList();
    } catch (_) {
      throw const AppException('Could not load your data.');
    }
  }

  /// Inserts when [item] has no id, otherwise updates. Returns the id.
  Future<int> save(T item) async {
    final map = Map<String, Object?>.of(item.toMap())..remove('id');
    try {
      if (item.id == null) return await db.insert(table, map);
      final n = await db.update(table, map, where: 'id = ?', whereArgs: [item.id]);
      if (n == 0) throw const AppException('This item no longer exists.');
      return item.id!;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Could not save. Please try again.');
    }
  }

  Future<void> delete(int id) async {
    try {
      await db.delete(table, where: 'id = ?', whereArgs: [id]);
    } catch (_) {
      throw const AppException('Could not delete. Please try again.');
    }
  }
}
