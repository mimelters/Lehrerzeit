import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../viewmodels/task_viewmodel.dart';

/// "12 / 28" with buttons to count finished items. Needs a task with a total.
class TaskProgressRow extends ConsumerWidget {
  final Task task;
  final Color color;
  const TaskProgressRow({super.key, required this.task, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = task.totalCount!;
    final done = task.doneCount;
    void change(int delta) =>
        ref.read(taskControllerProvider).changeProgress(task.id, delta);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          color: color,
          tooltip: 'Eins weniger',
          onPressed: done > 0 ? () => change(-1) : null,
        ),
        Text(
          '$done / $total',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontFeatures: [const FontFeature.tabularFigures()]),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          color: color,
          tooltip: 'Eins mehr',
          onPressed: done < total ? () => change(1) : null,
        ),
      ],
    );
  }
}
