import 'package:go_router/go_router.dart';

import '../ui/start/start_screen.dart';
import '../ui/entries/entries_screen.dart';
import '../ui/reports/reports_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../ui/tasks/tasks_screen.dart';
import '../ui/shell.dart';

final router = GoRouter(
  initialLocation: '/start',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/start', builder: (context, _) => const StartScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/tasks', builder: (context, _) => const TasksScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/entries', builder: (context, _) => const EntriesScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/reports', builder: (context, _) => const ReportsScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/settings', builder: (context, _) => const SettingsScreen()),
        ]),
      ],
    ),
  ],
);
