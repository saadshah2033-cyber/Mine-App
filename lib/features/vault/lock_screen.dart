import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../services/authentication_service.dart';

enum LockMode { setup, unlockVault, unlockApp, verify }

/// Asks for the PIN (or biometrics) unless the user authenticated within
/// the last minute. Returns true when the user is verified.
Future<bool> verifyIdentity(BuildContext context) async {
  final auth = AppDeps.auth;
  if (!auth.hasPin || auth.recentlyAuthenticated) return true;
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => const LockScreen(mode: LockMode.verify),
  ));
  return ok ?? false;
}

/// Opens the PIN setup flow. Returns true when a PIN was created.
Future<bool> setupPinFlow(BuildContext context) async {
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => const LockScreen(mode: LockMode.setup, popOnSuccess: true),
  ));
  return ok ?? false;
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.mode, this.popOnSuccess = false});

  final LockMode mode;
  final bool popOnSuccess;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _isSetup => widget.mode == LockMode.setup;
  bool get _pops => widget.mode == LockMode.verify || widget.popOnSuccess;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final pin = _pin.text;
    String? error = AuthenticationService.validatePin(pin);
    if (error == null && _isSetup && pin != _confirm.text) error = 'PINs do not match';
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_isSetup) {
        await AppDeps.auth.setupPin(pin);
      } else {
        error = await AppDeps.auth.unlockWithPin(pin);
      }
    } catch (_) {
      error = 'Authentication failed. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      _pin.clear();
      _confirm.clear();
      if (_pops) Navigator.of(context).pop(true);
    } else {
      _pin.clear();
    }
  }

  Future<void> _biometric() async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await AppDeps.auth.unlockWithBiometric();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null && _pops) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = switch (widget.mode) {
      LockMode.setup => 'Create your PIN',
      LockMode.unlockApp => 'LifeVault is locked',
      LockMode.unlockVault => 'Vault locked',
      LockMode.verify => 'Confirm it\'s you',
    };
    final subtitle = switch (widget.mode) {
      LockMode.setup =>
        'Your PIN encrypts the vault. It cannot be recovered if forgotten, so choose one you will remember.',
      LockMode.verify => 'Enter your PIN to continue.',
      _ => 'Enter your PIN to unlock.',
    };
    return Scaffold(
      appBar: _pops ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(_isSetup ? Icons.shield_outlined : Icons.lock_rounded,
                      size: 34, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(height: 20),
                Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 24),
                _pinField(_pin, 'PIN', autofocus: widget.mode != LockMode.unlockVault),
                if (_isSetup) ...[
                  const SizedBox(height: 12),
                  _pinField(_confirm, 'Confirm PIN'),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: scheme.error)),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_isSetup ? 'Create PIN' : 'Unlock'),
                  ),
                ),
                if (!_isSetup && AppDeps.auth.canUseBiometric) ...[
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _busy ? null : _biometric,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: const Text('Use biometrics'),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pinField(TextEditingController c, String label, {bool autofocus = false}) => TextField(
        controller: c,
        autofocus: autofocus,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: AppConstants.pinMaxLength,
        textAlign: TextAlign.center,
        enableSuggestions: false,
        autocorrect: false,
        style: const TextStyle(fontSize: 22, letterSpacing: 8),
        decoration: InputDecoration(labelText: label, counterText: ''),
        onSubmitted: (_) => _submit(),
      );
}
