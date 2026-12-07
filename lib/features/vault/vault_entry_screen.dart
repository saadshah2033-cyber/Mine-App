import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/vault_entry.dart';
import 'lock_screen.dart';
import 'vault_editor_screen.dart';
import 'vault_screen.dart';

/// Shows a vault entry with every sensitive value hidden by default.
/// Revealing or copying requires recent authentication.
class VaultEntryScreen extends StatefulWidget {
  const VaultEntryScreen({super.key, required this.entry});
  final VaultEntry entry;

  @override
  State<VaultEntryScreen> createState() => _VaultEntryScreenState();
}

class _VaultEntryScreenState extends State<VaultEntryScreen> {
  static Timer? _clipboardTimer;

  VaultSecrets? _secrets;
  final _revealed = <String>{};
  bool _busy = false;

  VaultEntry get _entry =>
      AppDeps.vault.items.firstWhere((e) => e.id == widget.entry.id, orElse: () => widget.entry);

  @override
  void initState() {
    super.initState();
    AppDeps.auth.addListener(_onAuthChanged);
    _load();
  }

  @override
  void dispose() {
    AppDeps.auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (!AppDeps.auth.isUnlocked && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _load() async {
    try {
      final s = await AppDeps.vaultRepo.reveal(_entry);
      if (mounted) setState(() => _secrets = s);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _toggleReveal(String field) async {
    if (_revealed.contains(field)) {
      setState(() => _revealed.remove(field));
      return;
    }
    if (!await verifyIdentity(context) || !mounted) return;
    setState(() => _revealed.add(field));
  }

  Future<void> _copy(String label, String value) async {
    if (!await verifyIdentity(context) || !mounted) return;
    await Clipboard.setData(ClipboardData(text: value));
    _clipboardTimer?.cancel();
    _clipboardTimer = Timer(const Duration(seconds: 30), () => Clipboard.setData(const ClipboardData(text: '')));
    if (mounted) showMessage(context, '$label copied. Clipboard clears in 30 seconds.');
  }

  Future<void> _edit() async {
    if (!await verifyIdentity(context) || !mounted || _secrets == null) return;
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => VaultEditorScreen(entry: _entry, secrets: _secrets),
    ));
    if (mounted && AppDeps.auth.isUnlocked) _load();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final ok = await confirmDialog(context,
        title: 'Delete entry?', message: '"${_entry.title}" will be permanently deleted.');
    if (!ok || !mounted || !await verifyIdentity(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      await AppDeps.vault.run(() => AppDeps.vaultRepo.delete(_entry.id!));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showMessage(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entry;
    final s = _secrets;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault entry'),
        actions: [
          IconButton(tooltip: 'Edit', onPressed: s == null ? null : _edit, icon: const Icon(Icons.edit_outlined)),
          IconButton(tooltip: 'Delete', onPressed: _busy ? null : _delete, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(vaultIcon(entry.category), color: scheme.onPrimaryContainer),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(entry.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                    Text(entry.category, style: TextStyle(color: scheme.onSurfaceVariant)),
                  ]),
                ),
              ]),
              const SizedBox(height: 20),
              for (final f in [
                ('Username', s.username),
                ('Password', s.password),
                ('Website', s.website),
                ('Notes', s.notes),
              ])
                if (f.$2.isNotEmpty) _field(f.$1, f.$2),
              if ([s.username, s.password, s.website, s.notes].every((v) => v.isEmpty))
                Text('No details stored.', style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              Text('Updated ${Fmt.dateTime(entry.updatedAt)}',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ]),
    );
  }

  Widget _field(String label, String value) {
    final shown = _revealed.contains(label);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(shown ? value : '••••••••', style: const TextStyle(fontSize: 16)),
            ]),
          ),
          IconButton(
            tooltip: shown ? 'Hide' : 'Reveal',
            onPressed: () => _toggleReveal(label),
            icon: Icon(shown ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          ),
          IconButton(
            tooltip: 'Copy',
            onPressed: () => _copy(label, value),
            icon: const Icon(Icons.copy_rounded),
          ),
        ]),
      ),
    );
  }
}
