import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/timer_notification.dart';
import '../data/database.dart';

class TimerState {
  final TimeEntry? runningEntry;
  final Category? runningCategory;
  final Task? runningTask;
  final Duration elapsed;

  const TimerState({
    this.runningEntry,
    this.runningCategory,
    this.runningTask,
    this.elapsed = Duration.zero,
  });

  bool get isRunning => runningEntry != null;

  /// Name for the notification and live activity, including the task if any.
  String? get activityName {
    final category = runningCategory?.name;
    if (category == null || runningTask == null) return category;
    return '$category · ${runningTask!.name}';
  }
}

class TimerViewModel extends Notifier<TimerState> {
  Timer? _ticker;
  Timer? _notificationTicker;

  @override
  TimerState build() {
    ref.onDispose(() {
      _ticker?.cancel();
      _notificationTicker?.cancel();
    });
    _restoreRunningEntry();
    return const TimerState();
  }

  AppDatabase get _db => ref.read(dbProvider);

  Future<void> _restoreRunningEntry() async {
    // Close all but the most recent running entry (defensive cleanup).
    final allRunning = await _db.entryDao.getAllRunning();
    if (allRunning.length > 1) {
      allRunning.sort((a, b) => b.startTime.compareTo(a.startTime));
      final now = DateTime.now();
      for (final orphan in allRunning.skip(1)) {
        await _db.entryDao.updateEntry(
          TimeEntriesCompanion(
            id: Value(orphan.id),
            endTime: Value(now),
            durationSeconds: Value(now.difference(orphan.startTime).inSeconds),
            isRunning: const Value(false),
          ),
        );
      }
    }

    final running = allRunning.isEmpty ? null : allRunning.first;
    if (running != null) {
      state = await _stateFor(running);
      _startTicker();
      _startNotificationTicker();
      final name = state.activityName;
      if (name != null) {
        await startLiveActivity(
          categoryName: name,
          startTime: running.startTime,
        );
      }
    }
  }

  Future<TimerState> _stateFor(TimeEntry entry) async {
    final category = await (_db.select(_db.categories)
          ..where((c) => c.id.equals(entry.categoryId)))
        .getSingleOrNull();
    final taskId = entry.taskId;
    final task = taskId == null ? null : await _db.taskDao.getById(taskId);
    return TimerState(
      runningEntry: entry,
      runningCategory: category,
      runningTask: task,
      elapsed: DateTime.now().difference(entry.startTime),
    );
  }

  /// Reloads the running entry with its category and task after one of them
  /// was changed elsewhere.
  Future<void> refresh() async {
    final id = state.runningEntry?.id;
    if (id == null) return;
    final entry = await (_db.select(_db.timeEntries)
          ..where((e) => e.id.equals(id)))
        .getSingleOrNull();
    if (entry == null || !entry.isRunning) return;
    final fresh = await _stateFor(entry);
    // The timer may have been stopped or switched in the meantime.
    if (state.runningEntry?.id != id) return;

    final nameChanged = fresh.activityName != state.activityName;
    state = fresh;
    final name = fresh.activityName;
    if (nameChanged && name != null) {
      await showTimerNotification(categoryName: name, elapsed: fresh.elapsed);
      await startLiveActivity(categoryName: name, startTime: entry.startTime);
    }
  }

  /// Books the running entry to [task], or to no task when null. Ignored if
  /// the task does not belong to the running category.
  Future<void> assignTask(Task? task) async {
    final entry = state.runningEntry;
    if (entry == null) return;
    if (task != null && task.categoryId != entry.categoryId) return;
    await _db.entryDao.updateEntry(
      TimeEntriesCompanion(id: Value(entry.id), taskId: Value(task?.id)),
    );
    await refresh();
  }

  Future<void> start(Category category, {Task? task}) async {
    // Stop both the in-memory entry and any DB-level orphan before starting.
    await stop();

    // Extra safety: close any remaining running entries in the DB
    // (e.g. created by a previous app instance that didn't get stopped).
    final orphan = await _db.entryDao.getRunningEntry();
    if (orphan != null) {
      final now = DateTime.now();
      await _db.entryDao.updateEntry(
        TimeEntriesCompanion(
          id: Value(orphan.id),
          endTime: Value(now),
          durationSeconds: Value(now.difference(orphan.startTime).inSeconds),
          isRunning: const Value(false),
        ),
      );
    }

    final id = await _db.entryDao.insertEntry(
      TimeEntriesCompanion(
        categoryId: Value(category.id),
        taskId: Value(task?.id),
        startTime: Value(DateTime.now()),
        isRunning: const Value(true),
        entryType: const Value('auto'),
      ),
    );
    final entry = await (_db.select(_db.timeEntries)
          ..where((e) => e.id.equals(id)))
        .getSingle();

    state = TimerState(
      runningEntry: entry,
      runningCategory: category,
      runningTask: task,
      elapsed: Duration.zero,
    );
    final name = state.activityName!;
    _startTicker();
    _startNotificationTicker();
    await showTimerNotification(
      categoryName: name,
      elapsed: Duration.zero,
    );
    await startLiveActivity(
      categoryName: name,
      startTime: entry.startTime,
    );
  }

  Future<void> stop() async {
    _ticker?.cancel();
    _notificationTicker?.cancel();

    // Always query DB directly — covers both the in-memory state entry
    // and any orphaned running entry left by a previous session.
    final running = state.runningEntry ?? await _db.entryDao.getRunningEntry();
    if (running == null) {
      state = const TimerState();
      return;
    }

    final now = DateTime.now();
    final duration = now.difference(running.startTime);

    await _db.entryDao.updateEntry(
      TimeEntriesCompanion(
        id: Value(running.id),
        endTime: Value(now),
        durationSeconds: Value(duration.inSeconds),
        isRunning: const Value(false),
      ),
    );
    state = const TimerState();
    await dismissTimerNotification();
    await stopLiveActivity();
  }

  /// Returns null on success, or an error message if the new start would
  /// overlap an existing completed entry.
  Future<String?> updateStartTime(DateTime newStart) async {
    final entry = state.runningEntry;
    if (entry == null) return null;
    if (newStart.isAfter(DateTime.now())) return null;

    // Check whether any completed entry occupies [newStart, now).
    final now = DateTime.now();
    final overlapping = await _db.entryDao.findOverlapping(
      newStart,
      now,
      excludeId: entry.id,
    );
    if (overlapping.isNotEmpty) {
      // Find the latest end time among all overlapping entries and suggest it.
      final latestEnd = overlapping
          .map((e) => e.endTime!)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      final hm =
          '${latestEnd.hour.toString().padLeft(2, '0')}:${latestEnd.minute.toString().padLeft(2, '0')}';
      return 'Überschneidung mit vorhandenem Eintrag. Frühestens ab $hm möglich.';
    }

    await _db.entryDao.updateEntry(
      TimeEntriesCompanion(
        id: Value(entry.id),
        startTime: Value(newStart),
      ),
    );
    final updated = await (_db.select(_db.timeEntries)
          ..where((e) => e.id.equals(entry.id)))
        .getSingle();
    state = TimerState(
      runningEntry: updated,
      runningCategory: state.runningCategory,
      runningTask: state.runningTask,
      elapsed: DateTime.now().difference(newStart),
    );
    final name = state.activityName;
    if (name != null) {
      await startLiveActivity(
        categoryName: name,
        startTime: newStart,
      );
    }
    return null;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final entry = state.runningEntry;
      if (entry != null) {
        state = TimerState(
          runningEntry: entry,
          runningCategory: state.runningCategory,
          runningTask: state.runningTask,
          elapsed: DateTime.now().difference(entry.startTime),
        );
      }
    });
  }

  void _startNotificationTicker() {
    _notificationTicker?.cancel();
    _notificationTicker = Timer.periodic(const Duration(seconds: 10), (_) {
      final s = state;
      final name = s.activityName;
      if (name != null) {
        showTimerNotification(
          categoryName: name,
          elapsed: s.elapsed,
        );
      }
    });
  }
}

final timerProvider = NotifierProvider<TimerViewModel, TimerState>(
  TimerViewModel.new,
);

