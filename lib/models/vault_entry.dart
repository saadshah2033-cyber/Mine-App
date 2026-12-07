import 'db_model.dart';

/// A vault entry as stored: sensitive fields are AES-GCM ciphertext
/// (base64). Title and category stay in plaintext for listing/search.
class VaultEntry implements DbModel {
  const VaultEntry({
    this.id,
    required this.title,
    required this.category,
    required this.usernameEnc,
    required this.passwordEnc,
    required this.websiteEnc,
    required this.notesEnc,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  final int? id;
  final String title;
  final String category;
  final String usernameEnc;
  final String passwordEnc;
  final String websiteEnc;
  final String notesEnc;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'category': category,
        'username_enc': usernameEnc,
        'password_enc': passwordEnc,
        'website_enc': websiteEnc,
        'notes_enc': notesEnc,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory VaultEntry.fromMap(Map<String, Object?> m) => VaultEntry(
        id: m['id'] as int,
        title: m['title'] as String,
        category: m['category'] as String,
        usernameEnc: m['username_enc'] as String,
        passwordEnc: m['password_enc'] as String,
        websiteEnc: m['website_enc'] as String,
        notesEnc: m['notes_enc'] as String,
        createdAt: fromMs(m['created_at']),
        updatedAt: fromMs(m['updated_at']),
      );
}

/// Decrypted sensitive values; only ever held in memory.
class VaultSecrets {
  const VaultSecrets({
    this.username = '',
    this.password = '',
    this.website = '',
    this.notes = '',
  });

  final String username;
  final String password;
  final String website;
  final String notes;
}
