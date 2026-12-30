import 'package:material_ui/material_ui.dart';

import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'log_pr_screen.dart';
import 'settings_screen.dart';

/// Top-level app shell with Material 3 bottom navigation for
/// Records, History, and Settings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  static const _screens = <Widget>[
    DashboardScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

  void _openLogPr() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const LogPrScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSettingsTab = _selectedIndex == 2;

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      floatingActionButton: isSettingsTab
          ? null
          : FloatingActionButton.extended(
              onPressed: _openLogPr,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Log PR'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events_rounded),
            label: 'Records',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
