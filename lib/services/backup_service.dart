import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/app_exception.dart';
import '../database/database_migrations.dart';
import '../database/database_service.dart';

/// Exports/imports all tables as structured JSON. Vault fields are copied
/// as ciphertext, together with the PIN-wrapped key, so a backup can be
/// restored with the PIN but never exposes plaintext secrets.
class BackupService {
  static const format = 1;
  static const maxBytes = 50 * 1024 * 1024;

  Database get _db => DatabaseService.instance.db;

  Future<Uint8List> export() async {
    try {
      final tables = <String, Object?>{};
      for (final t in DatabaseMigrations.tables) {
        tables[t] = await _db.query(t);
      }
      final json = jsonEncode({
        'app': AppConstants.appName,
        'format': format,
        'schema_version': DatabaseMigrations.latestVersion,
        'created_at': DateTime.now().toIso8601String(),
        'tables': tables,
      });
      return Uint8List.fromList(utf8.encode(json));
    } catch (_) {
      throw const AppException('Could not create the backup.');
    }
  }

  /// Validates and restores [bytes], replacing all existing data atomically.
  Future<void> restore(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const AppException('This file is not a valid LifeVault backup.');
    }
    final Map<String, Object?> tables;
    try {
      final data = jsonDecode(utf8.decode(bytes));
      if (data is! Map ||
          data['app'] != AppConstants.appName ||
          data['format'] != format ||
          data['tables'] is! Map) {
        throw const FormatException();
      }
      if ((data['schema_version'] as int? ?? 0) > DatabaseMigrations.latestVersion) {
        throw const AppException('This backup was made by a newer version of LifeVault.');
      }
      tables = Map<String, Object?>.from(data['tables'] as Map);
      for (final t in DatabaseMigrations.tables) {
        final rows = tables[t];
        if (rows != null && (rows is! List || rows.any((r) => r is! Map))) {
          throw const FormatException();
        }
      }
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('This file is not a valid LifeVault backup.');
    }

    try {
      await _db.transaction((txn) async {
        for (final t in DatabaseMigrations.tables) {
          await txn.delete(t);
        }
        for (final t in DatabaseMigrations.tables) {
          final columns = (await txn.rawQuery('PRAGMA table_info($t)'))
              .map((c) => c['name'] as String)
              .toSet();
          for (final row in (tables[t] as List?) ?? const []) {
            final clean = <String, Object?>{
              for (final e in (row as Map).entries)
                if (columns.contains(e.key)) e.key as String: e.value,
            };
            await txn.insert(t, clean);
          }
        }
        await DatabaseMigrations.seedCategories(txn);
      });
    } catch (_) {
      throw const AppException('The backup is damaged. Your existing data was kept.');
    }
  }
}
