import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/vault_entry.dart';
import 'lock_screen.dart';
import 'vault_editor_screen.dart';
import 'vault_entry_screen.dart';

IconData vaultIcon(String category) => switch (category) {
      'Personal information' => Icons.badge_outlined,
      'Login credentials' => Icons.key_rounded,
      'Website accounts' => Icons.language_rounded,
      'Wi-Fi passwords' => Icons.wifi_rounded,
      'Bank information' => Icons.account_balance_outlined,
      'Important documents' => Icons.description_outlined,
      'Secure notes' => Icons.lock_outline_rounded,
      _ => Icons.folder_outlined,
    };

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _category = 'All';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppDeps.auth,
      builder: (context, _) {
        final auth = AppDeps.auth;
        if (!auth.hasPin) return const LockScreen(mode: LockMode.setup);
        if (!auth.isUnlocked) return const LockScreen(mode: LockMode.unlockVault);
        return _buildUnlocked(context);
      },
    );
  }

  Widget _buildUnlocked(BuildContext context) {
    final categories = ['All', ...AppDeps.settings.categories(AppConstants.moduleVault)];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault'),
        actions: [
          IconButton(
            tooltip: 'Lock vault',
            icon: const Icon(Icons.lock_rounded),
            onPressed: AppDeps.auth.lock,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'vault-fab',
        tooltip: 'Add entry',
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VaultEditorScreen())),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: SearchField(
            controller: _search,
            hint: 'Search vault',
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        ChoiceChips<String>(
          values: categories,
          selected: _category,
          label: (c) => c,
          onSelected: (c) => setState(() => _category = c),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: StoreBuilder<VaultEntry>(
            store: AppDeps.vault,
            builder: (context, all) {
              final items = all
                  .where((e) => _category == 'All' || e.category == _category)
                  .where((e) => _query.isEmpty || e.title.toLowerCase().contains(_query))
                  .toList();
              if (all.isEmpty) {
                return const EmptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'Your vault is empty',
                  message: 'Store passwords, Wi-Fi keys and private details. Everything is encrypted on this device.',
                );
              }
              if (items.isEmpty) {
                return const EmptyState(icon: Icons.search_off_rounded, title: 'No matches', message: 'Try a different search or category.');
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => _VaultTile(entry: items[i]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _VaultTile extends StatelessWidget {
  const _VaultTile({required this.entry});
  final VaultEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VaultEntryScreen(entry: entry))),
      child: Row(children: [
        CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: Icon(vaultIcon(entry.category), color: scheme.onPrimaryContainer, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(entry.category, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
      ]),
    );
  }
}
