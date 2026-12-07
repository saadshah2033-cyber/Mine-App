import 'package:material_ui/material_ui.dart';

import '../core/errors/app_exception.dart';
import '../features/vault/lock_screen.dart';
import 'app_theme.dart';
import 'di.dart';
import 'navigation.dart';

class LifeVaultApp extends StatefulWidget {
  const LifeVaultApp({super.key});

  @override
  State<LifeVaultApp> createState() => _LifeVaultAppState();
}

class _LifeVaultAppState extends State<LifeVaultApp> with WidgetsBindingObserver {
  late Future<void> _init = AppDeps.init();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ErrorWidget.builder = (_) => const _FriendlyErrorWidget();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) AppDeps.auth.onPaused();
    if (state == AppLifecycleState.resumed) AppDeps.auth.onResumed();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppDeps.settings,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'LifeVault',
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: AppDeps.settings.themeMode,
        builder: (context, child) => Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => AppDeps.auth.touch(),
          child: _AppLockGate(child: child ?? const SizedBox()),
        ),
        home: FutureBuilder<void>(
          future: _init,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return _StartupError(
                message: friendlyError(snap.error!),
                onRetry: () => setState(() => _init = AppDeps.init()),
              );
            }
            return const MainShell();
          },
        ),
      ),
    );
  }
}

/// Covers the whole app (including pushed routes) when App Lock is active.
class _AppLockGate extends StatelessWidget {
  const _AppLockGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppDeps.auth,
      builder: (context, _) => Stack(
        children: [
          child,
          if (AppDeps.auth.appLocked)
            Positioned.fill(
              child: Overlay(initialEntries: [
                OverlayEntry(builder: (_) => const LockScreen(mode: LockMode.unlockApp)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.storage_rounded, size: 48),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
            ]),
          ),
        ),
      );
}

class _FriendlyErrorWidget extends StatelessWidget {
  const _FriendlyErrorWidget();

  @override
  Widget build(BuildContext context) => const Material(
        color: Colors.transparent,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('This section could not be displayed.', textAlign: TextAlign.center),
          ),
        ),
      );
}
