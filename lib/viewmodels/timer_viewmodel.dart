import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/timer_notification.dart';
import '../data/database.dart';

class TimerState {
  final TimeEntry? runningEntry;
  final Category? runningCategory;
  final Duration elapsed;

  const TimerState({
    this.runningEntry,
    this.runningCategory,
    this.elapsed = Duration.zero,
  });

  bool get isRunning => runningEntry != null;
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
            categoryId: Value(orphan.categoryId),
            startTime: Value(orphan.startTime),
            endTime: Value(now),
            durationSeconds: Value(now.difference(orphan.startTime).inSeconds),
            isRunning: const Value(false),
            entryType: const Value('auto'),
          ),
        );
      }
    }

    final running = allRunning.isEmpty ? null : allRunning.first;
    if (running != null) {
      final category = await (_db.select(_db.categories)
            ..where((c) => c.id.equals(running.categoryId)))
          .getSingleOrNull();
      state = TimerState(
        runningEntry: running,
        runningCategory: category,
        elapsed: DateTime.now().difference(running.startTime),
      );
      _startTicker();
      _startNotificationTicker();
      if (category != null) {
        await startLiveActivity(
          categoryName: category.name,
          startTime: running.startTime,
        );
      }
    }
  }

  Future<void> start(Category category) async {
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
          categoryId: Value(orphan.categoryId),
          startTime: Value(orphan.startTime),
          endTime: Value(now),
          durationSeconds: Value(now.difference(orphan.startTime).inSeconds),
          isRunning: const Value(false),
          entryType: const Value('auto'),
        ),
      );
    }

    final id = await _db.entryDao.insertEntry(
      TimeEntriesCompanion(
        categoryId: Value(category.id),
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
      elapsed: Duration.zero,
    );
    _startTicker();
    _startNotificationTicker();
    await showTimerNotification(
      categoryName: category.name,
      elapsed: Duration.zero,
    );
    await startLiveActivity(
      categoryName: category.name,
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
        categoryId: Value(running.categoryId),
        startTime: Value(running.startTime),
        endTime: Value(now),
        durationSeconds: Value(duration.inSeconds),
        isRunning: const Value(false),
        entryType: const Value('auto'),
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
        categoryId: Value(entry.categoryId),
        startTime: Value(newStart),
        isRunning: const Value(true),
        entryType: Value(entry.entryType),
      ),
    );
    final updated = await (_db.select(_db.timeEntries)
          ..where((e) => e.id.equals(entry.id)))
        .getSingle();
    state = TimerState(
      runningEntry: updated,
      runningCategory: state.runningCategory,
      elapsed: DateTime.now().difference(newStart),
    );
    if (state.runningCategory != null) {
      await startLiveActivity(
        categoryName: state.runningCategory!.name,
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
          elapsed: DateTime.now().difference(entry.startTime),
        );
      }
    });
  }

  void _startNotificationTicker() {
    _notificationTicker?.cancel();
    _notificationTicker = Timer.periodic(const Duration(seconds: 10), (_) {
      final s = state;
      if (s.runningCategory != null) {
        showTimerNotification(
          categoryName: s.runningCategory!.name,
          elapsed: s.elapsed,
        );
      }
    });
  }
}

final timerProvider = NotifierProvider<TimerViewModel, TimerState>(
  TimerViewModel.new,
);

