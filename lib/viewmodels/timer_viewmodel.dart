import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  @override
  TimerState build() {
    ref.onDispose(() => _ticker?.cancel());
    _restoreRunningEntry();
    return const TimerState();
  }

  AppDatabase get _db => ref.read(dbProvider);

  Future<void> _restoreRunningEntry() async {
    final running = await _db.entryDao.getRunningEntry();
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
    }
  }

  Future<void> start(Category category) async {
    // Stop any running entry first
    await stop();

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
  }

  Future<void> stop() async {
    final running = state.runningEntry;
    if (running == null) return;

    _ticker?.cancel();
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
}

final timerProvider = NotifierProvider<TimerViewModel, TimerState>(
  TimerViewModel.new,
);
