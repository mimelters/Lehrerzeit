import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/daos/entry_dao.dart';

final entriesProvider = StreamProvider<List<EntryWithCategory>>((ref) {
  return ref.watch(dbProvider).entryDao.watchCompletedWithCategory();
});

class ManualEntryController {
  final Ref ref;
  ManualEntryController(this.ref);

  AppDatabase get _db => ref.read(dbProvider);

  Future<List<TimeEntry>> overlaps(
    DateTime start,
    DateTime end, {
    int? excludeId,
  }) =>
      _db.entryDao.findOverlapping(start, end, excludeId: excludeId);

  Future<void> add({
    required int categoryId,
    int? taskId,
    required DateTime start,
    required DateTime end,
    String? note,
  }) async {
    await _db.entryDao.insertEntry(
      TimeEntriesCompanion(
        categoryId: Value(categoryId),
        taskId: Value(taskId),
        startTime: Value(start),
        endTime: Value(end),
        durationSeconds: Value(end.difference(start).inSeconds),
        note: Value(note),
        entryType: const Value('manual'),
        isRunning: const Value(false),
      ),
    );
  }

  Future<void> edit({
    required TimeEntry original,
    required int categoryId,
    int? taskId,
    required DateTime start,
    required DateTime end,
    String? note,
  }) async {
    await _db.entryDao.updateEntry(
      TimeEntriesCompanion(
        id: Value(original.id),
        categoryId: Value(categoryId),
        taskId: Value(taskId),
        startTime: Value(start),
        endTime: Value(end),
        durationSeconds: Value(end.difference(start).inSeconds),
        note: Value(note),
        entryType: Value(original.entryType),
        isRunning: const Value(false),
      ),
    );
  }

  Future<void> delete(int id) => _db.entryDao.deleteById(id);
}

final manualEntryProvider = Provider<ManualEntryController>(
  ManualEntryController.new,
);
