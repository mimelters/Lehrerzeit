import 'package:drift/drift.dart';

import '../database.dart';
import '../models/categories.dart';
import '../models/tasks.dart';
import '../models/time_entries.dart';

part 'task_dao.g.dart';

class TaskWithStats {
  final Task task;
  final Category category;

  /// Sum of all completed bookings; a running timer is not included.
  final Duration tracked;

  const TaskWithStats(this.task, this.category, this.tracked);

  /// Average time per finished item; null until there is something to average.
  Duration? get averagePerItem {
    if (task.totalCount == null || task.doneCount <= 0) return null;
    if (tracked <= Duration.zero) return null;
    return tracked ~/ task.doneCount;
  }

  /// Estimated time for the remaining items; null when unknown or finished.
  Duration? get estimatedRemaining {
    final average = averagePerItem;
    if (average == null) return null;
    final left = task.totalCount! - task.doneCount;
    return left > 0 ? average * left : null;
  }
}

@DriftAccessor(tables: [Tasks, Categories, TimeEntries])
class TaskDao extends DatabaseAccessor<AppDatabase> with _$TaskDaoMixin {
  TaskDao(super.db);

  Stream<List<TaskWithStats>> watchAllWithStats() {
    final seconds = timeEntries.durationSeconds.sum();
    final query = select(tasks).join([
      innerJoin(categories, categories.id.equalsExp(tasks.categoryId)),
      leftOuterJoin(
        timeEntries,
        timeEntries.taskId.equalsExp(tasks.id),
        useColumns: false,
      ),
    ])
      ..addColumns([seconds])
      ..groupBy([tasks.id]);
    return query.watch().map((rows) => rows
        .map((row) => TaskWithStats(
              row.readTable(tasks),
              row.readTable(categories),
              Duration(seconds: row.read(seconds) ?? 0),
            ))
        .toList());
  }

  Future<Task?> getById(int id) =>
      (select(tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Task> insertTask(TasksCompanion task) =>
      into(tasks).insertReturning(task);

  /// Writes only the columns present in [changes].
  Future<void> updateTask(int id, TasksCompanion changes) =>
      (update(tasks)..where((t) => t.id.equals(id))).write(changes);

  /// Adds [delta] to the finished items, kept within 0 and the total.
  Future<void> changeProgress(int id, int delta) => transaction(() async {
        final task = await getById(id);
        final total = task?.totalCount;
        if (task == null || total == null) return;
        await updateTask(
          id,
          TasksCompanion(
            doneCount: Value((task.doneCount + delta).clamp(0, total)),
          ),
        );
      });

  /// Deletes the task but keeps its bookings. Done by hand because SQLite
  /// foreign keys are not enabled in this database.
  Future<void> deleteTask(int id) => transaction(() async {
        await (update(timeEntries)..where((e) => e.taskId.equals(id)))
            .write(const TimeEntriesCompanion(taskId: Value(null)));
        await (delete(tasks)..where((t) => t.id.equals(id))).go();
      });

  Future<int> countForCategory(int categoryId) async {
    final count = countAll();
    final q = selectOnly(tasks)
      ..addColumns([count])
      ..where(tasks.categoryId.equals(categoryId));
    return (await q.getSingle()).read(count) ?? 0;
  }

  Future<int> entryCount(int taskId) async {
    final count = countAll();
    final q = selectOnly(timeEntries)
      ..addColumns([count])
      ..where(timeEntries.taskId.equals(taskId));
    return (await q.getSingle()).read(count) ?? 0;
  }

  Future<int> reassignCategory(int fromId, int toId) =>
      (update(tasks)..where((t) => t.categoryId.equals(fromId)))
          .write(TasksCompanion(categoryId: Value(toId)));
}
