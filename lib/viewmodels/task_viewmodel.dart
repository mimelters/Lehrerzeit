import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../data/daos/task_dao.dart';
import '../data/database.dart';
import 'timer_viewmodel.dart';

final tasksProvider = StreamProvider<List<TaskWithStats>>((ref) {
  return ref.watch(dbProvider).taskDao.watchAllWithStats();
});

/// Open tasks by due date (undated last), then oldest first.
List<TaskWithStats> openTasks(Iterable<TaskWithStats> all, {int? categoryId}) =>
    all
        .where((t) =>
            !t.task.isDone &&
            (categoryId == null || t.task.categoryId == categoryId))
        .toList()
      ..sort((a, b) {
        final dueA = a.task.dueDate;
        final dueB = b.task.dueDate;
        if (dueA != null && dueB != null) {
          final byDue = dueA.compareTo(dueB);
          if (byDue != 0) return byDue;
        } else if (dueA != null || dueB != null) {
          return dueA != null ? -1 : 1;
        }
        return a.task.id.compareTo(b.task.id);
      });

/// Completed tasks, newest first.
List<TaskWithStats> completedTasks(Iterable<TaskWithStats> all) =>
    all.where((t) => t.task.isDone).toList()
      ..sort((a, b) => b.task.id.compareTo(a.task.id));

/// A task is overdue from the day after its due date.
bool isOverdue(Task task, DateTime now) =>
    !task.isDone &&
    task.dueDate != null &&
    dayKey(task.dueDate!).isBefore(dayKey(now));

class TaskController {
  final Ref ref;
  TaskController(this.ref);

  TaskDao get _dao => ref.read(dbProvider).taskDao;

  Future<Task> add({
    required String name,
    required int categoryId,
    DateTime? dueDate,
    int? totalCount,
  }) =>
      _dao.insertTask(TasksCompanion.insert(
        name: name,
        categoryId: categoryId,
        dueDate: Value(dueDate),
        totalCount: Value(totalCount),
        createdAt: DateTime.now(),
      ));

  Future<Task> edit({
    required Task original,
    required String name,
    required int categoryId,
    DateTime? dueDate,
    int? totalCount,
  }) async {
    await _dao.updateTask(
      original.id,
      TasksCompanion(
        name: Value(name),
        categoryId: Value(categoryId),
        dueDate: Value(dueDate),
        totalCount: Value(totalCount),
      ),
    );
    // Pull the progress back into range if the total got smaller.
    await _dao.changeProgress(original.id, 0);
    await _refreshTimer();
    return (await _dao.getById(original.id))!;
  }

  Future<void> setDone(int id, bool isDone) async {
    await _dao.updateTask(id, TasksCompanion(isDone: Value(isDone)));
    await _refreshTimer();
  }

  Future<void> changeProgress(int id, int delta) async {
    await _dao.changeProgress(id, delta);
    await _refreshTimer();
  }

  Future<void> delete(int id) async {
    await _dao.deleteTask(id);
    await _refreshTimer();
  }

  Future<bool> hasEntries(int id) async => await _dao.entryCount(id) > 0;

  Future<void> _refreshTimer() async {
    if (ref.read(timerProvider.exists)) {
      await ref.read(timerProvider.notifier).refresh();
    }
  }
}

final taskControllerProvider = Provider<TaskController>(TaskController.new);
