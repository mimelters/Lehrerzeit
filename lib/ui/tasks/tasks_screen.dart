import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../data/daos/task_dao.dart';
import '../../data/database.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../../viewmodels/task_viewmodel.dart';
import '../../viewmodels/timer_viewmodel.dart';
import 'task_editor_sheet.dart';
import 'task_progress_row.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aufgaben')),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_task',
        tooltip: 'Neue Aufgabe',
        onPressed: () => _openEditor(context, ref),
        child: const Icon(Icons.add),
      ),
      body: ref.watch(tasksProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Fehler: $e')),
            data: (all) {
              if (all.isEmpty) return const _EmptyState();
              final open = openTasks(all);
              final completed = completedTasks(all);
              return ListView(
                padding: const EdgeInsets.only(bottom: 88),
                children: [
                  if (open.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Keine offenen Aufgaben.',
                          textAlign: TextAlign.center),
                    ),
                  for (final t in open) _TaskTile(data: t),
                  if (completed.isNotEmpty)
                    ExpansionTile(
                      title: Text('Erledigt (${completed.length})'),
                      children: [
                        for (final t in completed) _TaskTile(data: t),
                      ],
                    ),
                ],
              );
            },
          ),
    );
  }
}

Future<void> _openEditor(
  BuildContext context,
  WidgetRef ref, {
  Task? existing,
}) async {
  final cats = await ref.read(categoryProvider.future);
  final hasEntries = existing != null &&
      await ref.read(taskControllerProvider).hasEntries(existing.id);
  if (cats.isEmpty || !context.mounted) return;
  await showModalBottomSheet<Task>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => TaskEditorSheet(
      categories: cats,
      existing: existing,
      canChangeCategory: !hasEntries,
    ),
  );
}

class _TaskTile extends ConsumerWidget {
  final TaskWithStats data;
  const _TaskTile({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final task = data.task;
    final category = data.category;
    final color = Color(category.colorValue);
    final overdue = isOverdue(task, DateTime.now());
    final isRunning = ref.watch(
        timerProvider.select((s) => s.runningEntry?.taskId == task.id));
    final average = data.averagePerItem;
    final remaining = data.estimatedRemaining;
    final small = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: scheme.onSurfaceVariant);

    return Dismissible(
      key: ValueKey('task-${task.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red.shade700,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => ref.read(taskControllerProvider).delete(task.id),
      child: ListTile(
        leading: Checkbox(
          value: task.isDone,
          activeColor: color,
          onChanged: (v) =>
              ref.read(taskControllerProvider).setDone(task.id, v ?? false),
        ),
        title: Text(
          task.name,
          style: task.isDone
              ? TextStyle(
                  decoration: TextDecoration.lineThrough,
                  color: scheme.onSurfaceVariant)
              : null,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(categoryIconData(category.iconName),
                    size: 14, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '${category.name}  ·  ${formatDuration(data.tracked)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (task.dueDate != null)
              Text(
                '${overdue ? 'Überfällig seit' : 'Fällig am'} '
                '${formatDate(task.dueDate!)}',
                style: overdue
                    ? TextStyle(
                        color: scheme.error, fontWeight: FontWeight.w600)
                    : null,
              ),
            if (task.totalCount != null) ...[
              if (task.isDone)
                Text('${task.doneCount} / ${task.totalCount}')
              else
                TaskProgressRow(task: task, color: color),
              LinearProgressIndicator(
                value: task.doneCount / task.totalCount!,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
              if (average != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Ø ${average.inMinutes < 1 ? 'unter 1min' : formatDuration(average)} pro Stück'
                    '${remaining != null && !task.isDone ? '  ·  noch ca. ${formatDuration(remaining)}' : ''}',
                    style: small,
                  ),
                ),
            ],
          ],
        ),
        trailing: task.isDone && !isRunning
            ? null
            : IconButton(
                icon: Icon(isRunning
                    ? Icons.stop_circle_outlined
                    : Icons.play_circle_outline),
                color: isRunning ? Colors.red.shade700 : color,
                tooltip: isRunning ? 'Timer stoppen' : 'Timer starten',
                onPressed: () {
                  final timer = ref.read(timerProvider.notifier);
                  if (isRunning) {
                    timer.stop();
                  } else {
                    timer.start(category, task: task);
                  }
                },
              ),
        onTap: () => _openEditor(context, ref, existing: task),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aufgabe löschen?'),
        content: Text(
          '„${data.task.name}“ wird dauerhaft entfernt. '
          'Bereits gebuchte Zeiten bleiben ohne Aufgabe erhalten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.checklist, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text('Noch keine Aufgaben',
                style: text.titleMedium
                    ?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(
              'Lege z. B. „LK1 Klausur 1“ unter Korrekturen an.',
              textAlign: TextAlign.center,
              style:
                  text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
