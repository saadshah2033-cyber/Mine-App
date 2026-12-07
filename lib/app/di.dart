import 'package:material_ui/material_ui.dart';

import '../database/database_service.dart';
import '../database/repositories/expenses_repository.dart';
import '../database/repositories/notes_repository.dart';
import '../database/repositories/settings_repository.dart';
import '../database/repositories/tasks_repository.dart';
import '../database/repositories/vault_repository.dart';
import '../models/note.dart';
import '../models/task.dart';
import '../models/transaction.dart';
import '../models/vault_entry.dart';
import '../services/authentication_service.dart';
import '../services/backup_service.dart';
import '../services/encryption_service.dart';
import '../services/settings_service.dart';
import '../state/list_store.dart';

/// Application-wide service locator. Kept deliberately small: one instance
/// of each repository, service and store.
class AppDeps {
  AppDeps._();

  static final crypto = EncryptionService();
  static final settings = SettingsService(SettingsRepository());
  static final auth = AuthenticationService(settings, crypto);
  static final backup = BackupService();

  static final notesRepo = NotesRepository();
  static final tasksRepo = TasksRepository();
  static final expensesRepo = ExpensesRepository();
  static final vaultRepo = VaultRepository(crypto);

  static final notes = ListStore<Note>(notesRepo.getAll);
  static final tasks = ListStore<Task>(tasksRepo.getAll);
  static final transactions = ListStore<MoneyTxn>(expensesRepo.getAll);
  static final vault = ListStore<VaultEntry>(vaultRepo.getAll);

  /// Selected bottom-navigation tab.
  static final tab = ValueNotifier<int>(0);

  static Future<void> init() async {
    await DatabaseService.instance.init();
    await settings.load();
    await auth.init();
    await reloadData();
  }

  static Future<void> reloadData() async {
    await settings.load();
    await Future.wait([
      notes.refresh(),
      tasks.refresh(),
      transactions.refresh(),
      vault.refresh(),
    ]);
  }
}
