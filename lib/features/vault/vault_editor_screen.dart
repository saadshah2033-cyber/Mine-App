import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/vault_entry.dart';

class VaultEditorScreen extends StatefulWidget {
  const VaultEditorScreen({super.key, this.entry, this.secrets});

  final VaultEntry? entry;
  final VaultSecrets? secrets;

  @override
  State<VaultEditorScreen> createState() => _VaultEditorScreenState();
}

class _VaultEditorScreenState extends State<VaultEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.entry?.title);
  late final _username = TextEditingController(text: widget.secrets?.username);
  late final _password = TextEditingController(text: widget.secrets?.password);
  late final _website = TextEditingController(text: widget.secrets?.website);
  late final _notes = TextEditingController(text: widget.secrets?.notes);
  late String _category = widget.entry?.category ??
      AppDeps.settings.categories(AppConstants.moduleVault).first;
  bool _obscure = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    AppDeps.auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    AppDeps.auth.removeListener(_onAuthChanged);
    for (final c in [_title, _username, _password, _website, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onAuthChanged() {
    if (!AppDeps.auth.isUnlocked && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await AppDeps.vault.run(() => AppDeps.vaultRepo.saveEntry(
            existing: widget.entry,
            title: _title.text.trim(),
            category: _category,
            secrets: VaultSecrets(
              username: _username.text.trim(),
              password: _password.text,
              website: _website.text.trim(),
              notes: _notes.text.trim(),
            ),
          ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(title: Text(widget.entry == null ? 'New vault entry' : 'Edit entry')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Title is required' : null,
          ),
          gap,
          CategoryDropdown(
            options: AppDeps.settings.categories(AppConstants.moduleVault),
            value: _category,
            onChanged: (v) => setState(() => _category = v),
          ),
          gap,
          TextFormField(
            controller: _username,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Username / email', prefixIcon: Icon(Icons.person_outline)),
          ),
          gap,
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.key_rounded),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show' : 'Hide',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              ),
            ),
          ),
          gap,
          TextFormField(
            controller: _website,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Website', prefixIcon: Icon(Icons.language_rounded)),
          ),
          gap,
          TextFormField(
            controller: _notes,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(labelText: 'Notes', alignLabelWithHint: true),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Encrypting…' : 'Save securely'),
          ),
        ]),
      ),
    );
  }
}
