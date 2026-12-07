import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common_widgets.dart';
import '../../database/database_service.dart';
import '../../services/authentication_service.dart';
import '../expenses/expenses_screen.dart';
import '../vault/lock_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---- Security ------------------------------------------------------------

  Future<void> _changePin() async {
    final auth = AppDeps.auth;
    if (!auth.hasPin) {
      if (await setupPinFlow(context) && mounted) showMessage(context, 'PIN created');
      return;
    }
    final result = await showDialog<(String, String)>(context: context, builder: (_) => const _ChangePinDialog());
    if (result == null || !mounted) return;
    await _guard(() async {
      final error = await auth.changePin(result.$1, result.$2);
      if (!mounted) return;
      showMessage(context, error ?? 'PIN changed', error: error != null);
    });
  }

  Future<void> _toggleAppLock(bool value) async {
    final auth = AppDeps.auth;
    if (value && !auth.hasPin && !await setupPinFlow(context)) return;
    if (!mounted) return;
    if (!value && !await verifyIdentity(context)) return;
    await AppDeps.settings.setAppLock(value);
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value && !AppDeps.auth.isUnlocked) {
      if (!AppDeps.auth.hasPin && !await setupPinFlow(context)) return;
      if (!mounted || !await verifyIdentity(context)) return;
    }
    await _guard(() async {
      final error = await AppDeps.auth.setBiometric(value);
      if (error != null && mounted) showMessage(context, error, error: true);
    });
  }

  // ---- Data ----------------------------------------------------------------

  Future<void> _backup() => _guard(() async {
        final bytes = await AppDeps.backup.export();
        final uri = await FilePicker.saveFile(
          dialogTitle: 'Save LifeVault backup',
          fileName: 'lifevault-backup-${Fmt.compactDate(DateTime.now())}.json',
          bytes: bytes,
          mimeType: 'application/json',
        );
        if (uri != null && mounted) showMessage(context, 'Backup saved. Vault data stays encrypted.');
      });

  Future<void> _restore() async {
    final files = await FilePicker.pickFiles(dialogTitle: 'Choose a LifeVault backup');
    if (files.isEmpty || !mounted) return;
    final ok = await confirmDialog(context,
        title: 'Restore backup?',
        message: 'All current notes, tasks, transactions, vault entries and settings will be replaced. '
            'Vault entries will need the PIN that was used when the backup was made.',
        confirmLabel: 'Restore');
    if (!ok || !mounted || !await verifyIdentity(context)) return;
    await _guard(() async {
      final bytes = await files.first.readAsBytes();
      await AppDeps.backup.restore(bytes);
      await _afterDataChange();
      if (mounted) showMessage(context, 'Backup restored');
    });
  }

  Future<void> _clearData() async {
    final ok = await confirmDialog(context,
        title: 'Clear all data?',
        message: 'This permanently deletes every note, task, transaction, vault entry, your PIN and all settings. '
            'This cannot be undone.',
        confirmLabel: 'Clear everything');
    if (!ok || !mounted || !await verifyIdentity(context)) return;
    await _guard(() async {
      await DatabaseService.instance.clearAll();
      await _afterDataChange();
      if (mounted) showMessage(context, 'All data cleared');
    });
  }

  Future<void> _afterDataChange() async {
    await AppDeps.settings.load();
    await AppDeps.auth.resetAfterDataChange();
    await AppDeps.reloadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([AppDeps.settings, AppDeps.auth]),
        builder: (context, _) {
          final s = AppDeps.settings;
          final auth = AppDeps.auth;
          return AbsorbPointer(
            absorbing: _busy,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
              if (_busy) const LinearProgressIndicator(),
              const SectionHeader(title: 'Appearance'),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                  ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_outlined)),
                ],
                selected: {s.themeMode},
                onSelectionChanged: (v) => s.setThemeMode(v.first),
              ),
              const SectionHeader(title: 'Money'),
              _Group(children: [
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: const Text('Currency'),
                  trailing: DropdownButton<String>(
                    value: s.currency,
                    underline: const SizedBox(),
                    items: [
                      for (final c in AppConstants.currencies.keys) DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) {
                      if (v != null) s.setCurrency(v);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.savings_outlined),
                  title: const Text('Monthly budget'),
                  subtitle: Text(s.monthlyBudgetMinor > 0 ? Money.format(s.monthlyBudgetMinor, s.currency) : 'Not set'),
                  onTap: () => editBudget(context),
                ),
              ]),
              const SectionHeader(title: 'Security'),
              _Group(children: [
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: Text(auth.hasPin ? 'Change PIN' : 'Set up PIN'),
                  subtitle: const Text('Protects and encrypts your vault'),
                  onTap: _changePin,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.phonelink_lock_outlined),
                  title: const Text('App lock'),
                  subtitle: const Text('Require PIN when opening LifeVault'),
                  value: s.appLock && auth.hasPin,
                  onChanged: _toggleAppLock,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: const Text('Biometric unlock'),
                  subtitle: Text(auth.biometricAvailable ? 'Use fingerprint or face unlock' : 'Not available on this device'),
                  value: s.biometricEnabled && auth.biometricAvailable,
                  onChanged: auth.biometricAvailable ? _toggleBiometric : null,
                ),
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('Auto-lock after'),
                  trailing: DropdownButton<int>(
                    value: AppConstants.autoLockOptions.contains(s.autoLockMinutes) ? s.autoLockMinutes : 5,
                    underline: const SizedBox(),
                    items: [
                      for (final m in AppConstants.autoLockOptions)
                        DropdownMenuItem(value: m, child: Text('$m min')),
                    ],
                    onChanged: (v) {
                      if (v != null) s.setAutoLockMinutes(v);
                    },
                  ),
                ),
                if (auth.isUnlocked)
                  ListTile(
                    leading: const Icon(Icons.lock_rounded),
                    title: const Text('Lock now'),
                    onTap: auth.lock,
                  ),
              ]),
              const SectionHeader(title: 'Data'),
              _Group(children: [
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: const Text('Back up data'),
                  subtitle: const Text('Export a backup file (vault stays encrypted)'),
                  onTap: _backup,
                ),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore_rounded),
                  title: const Text('Restore backup'),
                  subtitle: const Text('Replace current data from a backup file'),
                  onTap: _restore,
                ),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
                  title: Text('Clear all data', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  onTap: _clearData,
                ),
              ]),
              const SectionHeader(title: 'About'),
              _Group(children: [
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About LifeVault'),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: AppConstants.appName,
                    applicationVersion: AppConstants.version,
                    applicationLegalese: 'A private, offline workspace for notes, tasks, money and secrets. '
                        'All data stays on this device.',
                  ),
                ),
                const ListTile(
                  leading: Icon(Icons.tag_rounded),
                  title: Text('Version'),
                  trailing: Text(AppConstants.version),
                ),
              ]),
            ]),
          );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      );
}

class _ChangePinDialog extends StatefulWidget {
  const _ChangePinDialog();

  @override
  State<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<_ChangePinDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final error = AuthenticationService.validatePin(_new.text) ??
        (_new.text != _confirm.text ? 'New PINs do not match' : null);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, (_old.text, _new.text));
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: AppConstants.pinMaxLength,
          decoration: InputDecoration(labelText: label, counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Change PIN'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _field(_old, 'Current PIN'),
            _field(_new, 'New PIN'),
            _field(_confirm, 'Confirm new PIN'),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _submit, child: const Text('Change')),
        ],
      );
}
