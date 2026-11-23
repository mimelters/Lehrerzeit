import 'package:drift/drift.dart';

import '../database.dart';
import '../models/time_entries.dart';

part 'entry_dao.g.dart';

@DriftAccessor(tables: [TimeEntries])
class EntryDao extends DatabaseAccessor<AppDatabase> with _$EntryDaoMixin {
  EntryDao(super.db);

  Stream<List<TimeEntry>> watchAll() =>
      (select(timeEntries)
            ..orderBy([(e) => OrderingTerm.desc(e.startTime)]))
          .watch();

  Future<TimeEntry?> getRunningEntry() =>
      (select(timeEntries)..where((e) => e.isRunning.equals(true)))
          .getSingleOrNull();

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

  Future<bool> updateEntry(TimeEntriesCompanion entry) =>
      update(timeEntries).replace(entry);

  Future<int> deleteById(int id) =>
      (delete(timeEntries)..where((e) => e.id.equals(id))).go();
}
