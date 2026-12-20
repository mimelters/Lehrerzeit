import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../viewmodels/task_viewmodel.dart';

/// What was chosen in [TaskPickerSheet]: an existing task, no task
/// (both null/false), or creating a new one.
typedef TaskPick = ({Task? task, bool create});

class TaskPickerSheet extends ConsumerWidget {
  final Category category;
  final int? selectedId;
  const TaskPickerSheet({super.key, required this.category, this.selectedId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(tasksProvider);
    final open = openTasks(tasksAsync.value ?? [], categoryId: category.id);
    final color = Color(category.colorValue);
    final check = Icon(Icons.check, color: color);

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Aufgabe für ${category.name}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ListTile(
            leading: Icon(Icons.add, color: color),
            title: const Text('Neue Aufgabe'),
            onTap: () =>
                Navigator.pop<TaskPick>(context, (task: null, create: true)),
          ),
          if (tasksAsync.isLoading)
            const Center(child: CircularProgressIndicator()),
          if (tasksAsync.hasError)
            ListTile(title: Text('Fehler: ${tasksAsync.error}')),
          for (final t in open)
            ListTile(
              leading: Icon(Icons.task_alt, color: color),
              title: Text(t.task.name),
              subtitle: t.task.dueDate == null
                  ? null
                  : Text('Fällig am ${formatDate(t.task.dueDate!)}'),
              trailing: t.task.id == selectedId ? check : null,
              onTap: () => Navigator.pop<TaskPick>(
                  context, (task: t.task, create: false)),
            ),
          ListTile(
            leading: const Icon(Icons.block),
            title: const Text('Ohne Aufgabe'),
            trailing: selectedId == null ? check : null,
            onTap: () =>
                Navigator.pop<TaskPick>(context, (task: null, create: false)),
          ),
        ],
      ),
    );
  }
}
