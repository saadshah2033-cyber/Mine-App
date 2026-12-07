import 'package:material_ui/material_ui.dart';

import '../features/expenses/expenses_screen.dart';
import '../features/home/home_screen.dart';
import '../features/notes/notes_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/vault/vault_screen.dart';
import 'di.dart';

/// Bottom-navigation shell. IndexedStack preserves each tab's state.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
    NavigationDestination(icon: Icon(Icons.sticky_note_2_outlined), selectedIcon: Icon(Icons.sticky_note_2_rounded), label: 'Notes'),
    NavigationDestination(icon: Icon(Icons.check_circle_outline), selectedIcon: Icon(Icons.check_circle_rounded), label: 'Tasks'),
    NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'Expenses'),
    NavigationDestination(icon: Icon(Icons.lock_outline_rounded), selectedIcon: Icon(Icons.lock_rounded), label: 'Vault'),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppDeps.tab,
      builder: (context, index, _) => PopScope(
        canPop: index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) AppDeps.tab.value = 0;
        },
        child: Scaffold(
          body: IndexedStack(
            index: index,
            children: const [
              HomeScreen(),
              NotesScreen(),
              TasksScreen(),
              ExpensesScreen(),
              VaultScreen(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => AppDeps.tab.value = i,
            destinations: _destinations,
          ),
        ),
      ),
    );
  }
}
