import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class AppShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const AppShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        // Compact labels so that "Einstellungen" fits next to four other tabs.
        labelTextStyle: WidgetStatePropertyAll(
          Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(fontSize: 11, letterSpacing: 0),
        ),
        selectedIndex: shell.currentIndex,
        onDestinationSelected: shell.goBranch,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.timer), label: 'Start'),
          NavigationDestination(
              icon: Icon(Icons.checklist), label: 'Aufgaben'),
          NavigationDestination(icon: Icon(Icons.list), label: 'Einträge'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart), label: 'Auswertung'),
          NavigationDestination(
              icon: Icon(Icons.settings), label: 'Einstellungen'),
        ],
      ),
    );
  }
}
