import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/viewmodels/report_viewmodel.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> seed(int categoryId, DateTime start, Duration dur) {
    return db.entryDao.insertEntry(
      TimeEntriesCompanion(
        categoryId: Value(categoryId),
        startTime: Value(start),
        endTime: Value(start.add(dur)),
        durationSeconds: Value(dur.inSeconds),
        entryType: const Value('manual'),
        isRunning: const Value(false),
      ),
    );
  }

  test('weekly report totals, sorts categories, and fills weekday buckets',
      () async {
    final cats = await db.categoryDao.getAll();
    final unterricht = cats.firstWhere((c) => c.name == 'Unterricht');
    final korrekturen = cats.firstWhere((c) => c.name == 'Korrekturen');

    // Monday of the current week at 08:00.
    final monday = mondayOf(DateTime.now()).add(const Duration(hours: 8));
    await seed(unterricht.id, monday, const Duration(hours: 2));
    await seed(korrekturen.id, monday, const Duration(hours: 1));
    // Wednesday 1h Unterricht.
    await seed(unterricht.id, monday.add(const Duration(days: 2)),
        const Duration(hours: 1));

    final data = await container.read(reportDataProvider.future);

    expect(data.total, const Duration(hours: 4));
    // Unterricht (3h) ranks above Korrekturen (1h).
    expect(data.byCategory.first.category.name, 'Unterricht');
    expect(data.byCategory.first.duration, const Duration(hours: 3));
    expect(data.byCategory[1].duration, const Duration(hours: 1));
    // 7 weekday buckets; Mon = 3h, Wed = 1h, others 0.
    expect(data.buckets.length, 7);
    expect(data.buckets[0].duration, const Duration(hours: 3)); // Mo
    expect(data.buckets[2].duration, const Duration(hours: 1)); // Mi
    expect(data.buckets[4].duration, Duration.zero); // Fr
  });

  test('avg per active day divides by distinct days, not calendar span',
      () async {
    final cats = await db.categoryDao.getAll();
    final id = cats.first.id;
    final monday = mondayOf(DateTime.now()).add(const Duration(hours: 8));
    // 2h on Monday, 4h on Tuesday => 2 active days, 6h total => avg 3h.
    await seed(id, monday, const Duration(hours: 2));
    await seed(id, monday.add(const Duration(days: 1)),
        const Duration(hours: 4));

    final data = await container.read(reportDataProvider.future);
    expect(data.avgPerActiveDay, const Duration(hours: 3));
  });

  test('empty period reports no data', () async {
    final data = await container.read(reportDataProvider.future);
    expect(data.hasData, false);
    expect(data.total, Duration.zero);
    expect(data.byCategory, isEmpty);
  });
}
