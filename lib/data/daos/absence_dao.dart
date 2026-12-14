import 'package:drift/drift.dart';

import '../database.dart';
import '../models/absence_days.dart';

part 'absence_dao.g.dart';

@DriftAccessor(tables: [AbsenceDays])
class AbsenceDao extends DatabaseAccessor<AppDatabase>
    with _$AbsenceDaoMixin {
  AbsenceDao(super.db);

  Stream<List<AbsenceDay>> watchAll() =>
      (select(absenceDays)
            ..orderBy([(a) => OrderingTerm.desc(a.date)]))
          .watch();

  Future<List<AbsenceDay>> getForRange(DateTime start, DateTime end) =>
      (select(absenceDays)
            ..where((a) =>
                a.date.isBiggerOrEqualValue(start) &
                a.date.isSmallerThanValue(end)))
          .get();

  Future<int> insert(AbsenceDaysCompanion entry) =>
      into(absenceDays).insert(entry);

  Future<bool> updateEntry(AbsenceDaysCompanion entry) =>
      update(absenceDays).replace(entry);

  Future<int> deleteById(int id) =>
      (delete(absenceDays)..where((a) => a.id.equals(id))).go();
}
