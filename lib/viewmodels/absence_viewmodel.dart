import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/models/absence_days.dart';

class AbsenceViewModel extends AsyncNotifier<List<AbsenceDay>> {
  @override
  Future<List<AbsenceDay>> build() {
    return ref.watch(dbProvider).absenceDao.watchAll().first;
  }

  AppDatabase get _db => ref.read(dbProvider);

  Future<void> add({
    required DateTime date,
    required AbsenceType type,
    String? note,
  }) async {
    await _db.absenceDao.insert(AbsenceDaysCompanion(
      date: Value(DateTime(date.year, date.month, date.day)),
      absenceType: Value(type.name),
      note: Value(note),
    ));
    ref.invalidateSelf();
  }

  Future<void> delete(int id) async {
    await _db.absenceDao.deleteById(id);
    ref.invalidateSelf();
  }
}

final absenceProvider =
    AsyncNotifierProvider<AbsenceViewModel, List<AbsenceDay>>(
  AbsenceViewModel.new,
);

/// Reactive stream variant used in the entries screen.
final absenceStreamProvider = StreamProvider<List<AbsenceDay>>((ref) {
  return ref.watch(dbProvider).absenceDao.watchAll();
});
