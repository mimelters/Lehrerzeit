import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lehrerzeit/data/daos/task_dao.dart';
import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/viewmodels/category_viewmodel.dart';
import 'package:lehrerzeit/viewmodels/settings_viewmodel.dart';
import 'package:lehrerzeit/viewmodels/task_viewmodel.dart';
import 'package:lehrerzeit/viewmodels/timer_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;

  ProviderContainer newContainer() =>
      ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = newContainer();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<Category> category(String name) async =>
      (await db.categoryDao.getAll()).firstWhere((c) => c.name == name);

  Future<Task> addTask(String name, Category cat,
          {DateTime? due, int? total}) =>
      container.read(taskControllerProvider).add(
          name: name, categoryId: cat.id, dueDate: due, totalCount: total);

  Future<int> book(Category cat, Task? task, int seconds) {
    final start = DateTime(2026, 1, 5, 8);
    return db.entryDao.insertEntry(TimeEntriesCompanion(
      categoryId: Value(cat.id),
      taskId: Value(task?.id),
      startTime: Value(start),
      endTime: Value(start.add(Duration(seconds: seconds))),
      durationSeconds: Value(seconds),
    ));
  }

  Future<TaskWithStats> stats(Task task) async =>
      (await db.taskDao.watchAllWithStats().first)
          .firstWhere((t) => t.task.id == task.id);

  group('templates', () {
    test('switching to Studierende replaces unused categories', () async {
      await container
          .read(categoryPresetProvider.notifier)
          .set(CategoryPreset.studierende);
      final names = (await db.categoryDao.getAll()).map((c) => c.name);
      expect(names, contains('Prüfungsvorbereitung'));
      expect(names, isNot(contains('Korrekturen')));
      expect(await container.read(categoryPresetProvider.future),
          CategoryPreset.studierende);
    });

    test('the stored value sapEducation is still recognised', () async {
      await db.settingsDao.set(categoryPresetKey, 'sapEducation');
      expect(await container.read(categoryPresetProvider.future),
          CategoryPreset.sapEducation);
    });

    test('a category with only a task survives a template switch', () async {
      final task = await addTask('LK1 Klausur 1', await category('Korrekturen'));
      await db.resetCategoriesToPreset(CategoryPreset.studierende);
      expect((await stats(task)).category.name, 'Korrekturen');
    });
  });

  group('progress', () {
    test('average and remaining follow tracked time', () async {
      final cat = await category('Korrekturen');
      final task = await addTask('Klausur', cat, total: 4);
      await book(cat, task, 3600);
      await book(cat, task, 1800);
      await book(cat, null, 999); // not part of the task

      var s = await stats(task);
      expect(s.tracked, const Duration(minutes: 90));
      expect(s.averagePerItem, isNull); // nothing finished yet
      expect(s.estimatedRemaining, isNull);

      final controller = container.read(taskControllerProvider);
      await controller.changeProgress(task.id, 3);
      s = await stats(task);
      expect(s.averagePerItem, const Duration(minutes: 30));
      expect(s.estimatedRemaining, const Duration(minutes: 30));

      await controller.changeProgress(task.id, 1);
      s = await stats(task);
      expect(s.estimatedRemaining, isNull); // all done
    });

    test('count stays in range, also when the total shrinks', () async {
      final cat = await category('Korrekturen');
      final task = await addTask('Klausur', cat, total: 5);
      final controller = container.read(taskControllerProvider);
      await controller.changeProgress(task.id, -1);
      expect((await stats(task)).task.doneCount, 0);
      await controller.changeProgress(task.id, 9);
      expect((await stats(task)).task.doneCount, 5);
      final edited = await controller.edit(
          original: task, name: 'Klausur', categoryId: cat.id, totalCount: 2);
      expect(edited.doneCount, 2);
    });
  });

  test('open tasks: by due date, undated last, completed excluded', () async {
    final cat = await category('Korrekturen');
    await addTask('undated', cat);
    await addTask('late', cat, due: DateTime(2026, 3, 1));
    await addTask('early', cat, due: DateTime(2026, 2, 1));
    final done = await addTask('done', cat);
    await container.read(taskControllerProvider).setDone(done.id, true);
    final all = await db.taskDao.watchAllWithStats().first;
    expect(openTasks(all).map((t) => t.task.name),
        ['early', 'late', 'undated']);
    expect(completedTasks(all).single.task.name, 'done');
  });

  test('a task is overdue only after its due day', () async {
    final task = await addTask('x', await category('Korrekturen'),
        due: DateTime(2026, 2, 1));
    expect(isOverdue(task, DateTime(2026, 2, 1, 23, 59)), false);
    expect(isOverdue(task, DateTime(2026, 2, 2)), true);
  });

  test('deleting a task keeps its bookings', () async {
    final cat = await category('Korrekturen');
    final task = await addTask('x', cat);
    await book(cat, task, 60);
    await container.read(taskControllerProvider).delete(task.id);
    expect((await db.entryDao.watchAll().first).single.taskId, isNull);
    expect(await db.taskDao.getById(task.id), isNull);
  });

  group('timer', () {
    test('task survives start-time change, restart and stop', () async {
      final cat = await category('Korrekturen');
      final task = await addTask('LK1 Klausur 1', cat);
      final timer = container.read(timerProvider.notifier);
      await timer.start(cat);
      await timer.assignTask(task);
      expect(container.read(timerProvider).activityName,
          'Korrekturen · LK1 Klausur 1');

      final newStart = DateTime.now().subtract(const Duration(minutes: 10));
      expect(await timer.updateStartTime(newStart), isNull);
      expect(container.read(timerProvider).runningTask?.id, task.id);

      // Simulate an app restart on the same database.
      container.dispose();
      container = newContainer();
      container.listen(timerProvider, (_, _) {});
      for (var i = 0;
          i < 200 && !container.read(timerProvider).isRunning;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(container.read(timerProvider).runningTask?.name, 'LK1 Klausur 1');

      await container.read(timerProvider.notifier).stop();
      final entry = (await db.entryDao.watchAll().first).single;
      expect(entry.taskId, task.id);
      expect(entry.categoryId, cat.id);
      expect(entry.isRunning, false);
      expect(entry.durationSeconds, greaterThanOrEqualTo(590));
    });

    test('a task of another category is not assigned', () async {
      final task = await addTask('x', await category('Korrekturen'));
      final timer = container.read(timerProvider.notifier);
      await timer.start(await category('Unterricht'));
      await timer.assignTask(task);
      expect(container.read(timerProvider).runningTask, isNull);
      await timer.stop();
    });

    test('merging the running category moves entry and tasks', () async {
      final from = await category('Korrekturen');
      final to = await category('Verwaltung');
      final task = await addTask('x', from);
      final timer = container.read(timerProvider.notifier);
      await timer.start(from, task: task);
      await container
          .read(categoryProvider.notifier)
          .reassignAndDelete(from.id, to.id);
      expect(container.read(timerProvider).runningCategory?.id, to.id);
      await timer.stop();
      final entry = (await db.entryDao.watchAll().first).single;
      expect(entry.categoryId, to.id);
      expect((await stats(task)).category.id, to.id);
    });
  });

  test('upgrade from schema 3 keeps existing data', () async {
    final old = AppDatabase.forTesting(NativeDatabase.memory(setup: (raw) {
      raw.execute('''
CREATE TABLE categories (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, color_value INTEGER NOT NULL,
  icon_name TEXT NOT NULL DEFAULT 'label',
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_default INTEGER NOT NULL DEFAULT 0);
CREATE TABLE time_entries (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  start_time INTEGER NOT NULL, end_time INTEGER, duration_seconds INTEGER,
  note TEXT, entry_type TEXT NOT NULL DEFAULT 'auto',
  is_running INTEGER NOT NULL DEFAULT 0);
CREATE TABLE app_settings ("key" TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL);
INSERT INTO categories (id, name, color_value) VALUES (7, 'Alt', 1);
INSERT INTO time_entries (category_id, start_time, end_time, duration_seconds, note)
  VALUES (7, 1000, 1060, 60, 'Notiz');
PRAGMA user_version = 3;
''');
    }));
    addTearDown(old.close);
    final row = (await old.entryDao.watchCompletedWithCategory().first).single;
    expect(row.category.name, 'Alt');
    expect(row.entry.note, 'Notiz');
    expect(row.entry.durationSeconds, 60);
    expect(row.task, isNull);
    final task = await old.taskDao.insertTask(TasksCompanion.insert(
        categoryId: 7, name: 'neu', createdAt: DateTime(2026)));
    expect(task.doneCount, 0);
  });
}
