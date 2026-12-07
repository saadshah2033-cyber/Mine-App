import '../../core/errors/app_exception.dart';
import '../../models/vault_entry.dart';
import '../../services/encryption_service.dart';
import 'base_repository.dart';

/// Stores vault entries with sensitive fields encrypted by
/// [EncryptionService]. Plaintext secrets never reach the database.
class VaultRepository extends BaseRepository<VaultEntry> {
  VaultRepository(this._crypto);
  final EncryptionService _crypto;

  @override
  String get table => 'vault_entries';
  @override
  String get defaultOrder => 'title COLLATE NOCASE ASC';
  @override
  VaultEntry fromMap(Map<String, Object?> map) => VaultEntry.fromMap(map);

  Future<int> saveEntry({
    VaultEntry? existing,
    required String title,
    required String category,
    required VaultSecrets secrets,
  }) async {
    final now = DateTime.now();
    final entry = VaultEntry(
      id: existing?.id,
      title: title,
      category: category,
      usernameEnc: await _crypto.encrypt(secrets.username),
      passwordEnc: await _crypto.encrypt(secrets.password),
      websiteEnc: await _crypto.encrypt(secrets.website),
      notesEnc: await _crypto.encrypt(secrets.notes),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    return save(entry);
  }

  Future<VaultSecrets> reveal(VaultEntry e) async {
    try {
      return VaultSecrets(
        username: await _crypto.decrypt(e.usernameEnc),
        password: await _crypto.decrypt(e.passwordEnc),
        website: await _crypto.decrypt(e.websiteEnc),
        notes: await _crypto.decrypt(e.notesEnc),
      );
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('This entry could not be decrypted.');
    }
  }
}
