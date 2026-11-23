import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/viewmodels/category_viewmodel.dart';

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

  Future<List<Category>> read() =>
      container.read(categoryProvider.future);

  test('add appends a new category at the end', () async {
    await read(); // ensure seeded
    await container.read(categoryProvider.notifier).add(
          name: 'Pausenaufsicht',
          colorValue: 0xFF123456,
          iconName: 'event',
        );
    final cats = await db.categoryDao.getAll();
    expect(cats.last.name, 'Pausenaufsicht');
    expect(cats.last.sortOrder, cats.length - 1);
  });

  test('edit changes name, color, and icon', () async {
    final cats = await read();
    final target = cats.first;
    await container.read(categoryProvider.notifier).edit(
          original: target,
          name: 'Geändert',
          colorValue: 0xFF999999,
          iconName: 'science',
        );
    final updated =
        (await db.categoryDao.getAll()).firstWhere((c) => c.id == target.id);
    expect(updated.name, 'Geändert');
    expect(updated.colorValue, 0xFF999999);
    expect(updated.iconName, 'science');
  });

  test('entryCount reflects referencing entries and blocks nothing when 0',
      () async {
    final cats = await read();
    final id = cats.first.id;
    expect(await container.read(categoryProvider.notifier).entryCount(id), 0);

    final now = DateTime.now();
    await db.entryDao.insertEntry(TimeEntriesCompanion(
      categoryId: Value(id),
      startTime: Value(now),
      endTime: Value(now.add(const Duration(hours: 1))),
      durationSeconds: const Value(3600),
      isRunning: const Value(false),
    ));
    expect(await container.read(categoryProvider.notifier).entryCount(id), 1);
  });

  test('delete removes an unused category', () async {
    final before = await read();
    final id = before.last.id;
    await container.read(categoryProvider.notifier).delete(id);
    final after = await db.categoryDao.getAll();
    expect(after.any((c) => c.id == id), false);
    expect(after.length, before.length - 1);
  });

  test('reorder moves a category and renumbers sortOrder', () async {
    final before = await read();
    final firstName = before.first.name;
    // Move index 0 to index 2 (post-removal semantics).
    await container.read(categoryProvider.notifier).reorder(0, 2);
    final after = await db.categoryDao.getAll();
    expect(after[2].name, firstName);
    for (var i = 0; i < after.length; i++) {
      expect(after[i].sortOrder, i);
    }
  });
}
