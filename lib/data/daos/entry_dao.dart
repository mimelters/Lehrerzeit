import 'package:drift/drift.dart';

import '../database.dart';
import '../models/categories.dart';
import '../models/tasks.dart';
import '../models/time_entries.dart';

part 'entry_dao.g.dart';

class EntryWithCategory {
  final TimeEntry entry;
  final Category category;
  final Task? task;
  const EntryWithCategory(this.entry, this.category, [this.task]);
}

@DriftAccessor(tables: [TimeEntries, Categories, Tasks])
class EntryDao extends DatabaseAccessor<AppDatabase> with _$EntryDaoMixin {
  EntryDao(super.db);

  Stream<List<TimeEntry>> watchAll() =>
      (select(timeEntries)
            ..orderBy([(e) => OrderingTerm.desc(e.startTime)]))
          .watch();

  // Completed entries (timer no longer running) joined with their category,
  // newest first — this is what the history list shows.
  Stream<List<EntryWithCategory>> watchCompletedWithCategory() {
    final query = (select(timeEntries)
          ..where((e) => e.isRunning.equals(false))
          ..orderBy([(e) => OrderingTerm.desc(e.startTime)]))
        .join([
      innerJoin(categories, categories.id.equalsExp(timeEntries.categoryId)),
      leftOuterJoin(tasks, tasks.id.equalsExp(timeEntries.taskId)),
    ]);
    return query.watch().map((rows) => rows
        .map((row) => EntryWithCategory(
              row.readTable(timeEntries),
              row.readTable(categories),
              row.readTableOrNull(tasks),
            ))
        .toList());
  }

  // Bookings overlapping [start, end), optionally ignoring one entry (when
  // editing). Used to warn on manual entries per the spec.
  Future<List<TimeEntry>> findOverlapping(
    DateTime start,
    DateTime end, {
    int? excludeId,
  }) {
    return (select(timeEntries)
          ..where((e) {
            final hasEnd = e.endTime.isNotNull();
            final overlaps = e.startTime.isSmallerThanValue(end) &
                e.endTime.isBiggerThanValue(start);
            var cond = hasEnd & overlaps;
            if (excludeId != null) {
              cond = cond & e.id.equals(excludeId).not();
            }
            return cond;
          }))
        .get();
  }

  Future<TimeEntry?> getRunningEntry() =>
      (select(timeEntries)
            ..where((e) => e.isRunning.equals(true))
            ..orderBy([(e) => OrderingTerm.desc(e.startTime)])
            ..limit(1))
          .getSingleOrNull();

  Future<List<TimeEntry>> getAllRunning() =>
      (select(timeEntries)..where((e) => e.isRunning.equals(true))).get();

  Future<int> countForCategory(int categoryId) async {
    final count = countAll();
    final q = selectOnly(timeEntries)
      ..addColumns([count])
      ..where(timeEntries.categoryId.equals(categoryId));
    final row = await q.getSingle();
    return row.read(count) ?? 0;
  }

  Future<List<TimeEntry>> getForWeek(DateTime weekStart) {
    final weekEnd = weekStart.add(const Duration(days: 7));
    return (select(timeEntries)
          ..where(
            (e) =>
                e.startTime.isBiggerOrEqualValue(weekStart) &
                e.startTime.isSmallerThanValue(weekEnd),
          )
          ..orderBy([(e) => OrderingTerm.asc(e.startTime)]))
        .get();
  }

  Future<List<TimeEntry>> getForMonth(int year, int month) {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);
    return (select(timeEntries)
          ..where(
            (e) =>
                e.startTime.isBiggerOrEqualValue(start) &
                e.startTime.isSmallerThanValue(end),
          )
          ..orderBy([(e) => OrderingTerm.asc(e.startTime)]))
        .get();
  }

  Future<int> insertEntry(TimeEntriesCompanion entry) =>
      into(timeEntries).insert(entry);

  /// Writes only the columns present in [entry]; `id` is required. All other
  /// columns (e.g. the task) keep their value.
  Future<bool> updateEntry(TimeEntriesCompanion entry) async {
    final rows = await (update(timeEntries)
          ..where((e) => e.id.equals(entry.id.value)))
        .write(entry);
    return rows > 0;
  }

  Future<int> deleteById(int id) =>
      (delete(timeEntries)..where((e) => e.id.equals(id))).go();

  Future<int> reassignCategory(int fromId, int toId) =>
      (update(timeEntries)..where((e) => e.categoryId.equals(fromId)))
          .write(TimeEntriesCompanion(categoryId: Value(toId)));
}
