import 'package:sqflite/sqflite.dart';

import '../../models/category.dart';
import '../database_service.dart';

/// Key/value settings plus category lookup.
class SettingsRepository {
  Database get _db => DatabaseService.instance.db;

  Future<Map<String, String>> getAll() async {
    final rows = await _db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  Future<void> set(String key, String value) => _db.insert(
        'settings',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> remove(String key) =>
      _db.delete('settings', where: 'key = ?', whereArgs: [key]);

  /// module -> ordered category names.
  Future<Map<String, List<String>>> categories() async {
    final rows = await _db.query('categories', orderBy: 'id ASC');
    final result = <String, List<String>>{};
    for (final c in rows.map(Category.fromMap)) {
      result.putIfAbsent(c.module, () => []).add(c.name);
    }
    return result;
  }
}
