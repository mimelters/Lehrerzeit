import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:lehrerzeit/core/csv_export.dart';
import 'package:lehrerzeit/data/database.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  test('CSV starts with a UTF-8 BOM and keeps umlauts and tasks', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final cat = (await db.categoryDao.getAll())
        .firstWhere((c) => c.name == 'Elterngespräche');
    final task = await db.taskDao.insertTask(TasksCompanion.insert(
      categoryId: cat.id,
      name: 'Müller; 10b',
      createdAt: DateTime(2026),
    ));
    final start = DateTime(2026, 1, 5, 8);
    await db.entryDao.insertEntry(TimeEntriesCompanion(
      categoryId: Value(cat.id),
      taskId: Value(task.id),
      startTime: Value(start),
      endTime: Value(start.add(const Duration(hours: 1))),
      durationSeconds: const Value(3600),
      note: const Value('Rückruf'),
    ));

    final csv = await CsvExportService(db).buildCsv();

    expect(utf8.encode(csv).take(3), [0xEF, 0xBB, 0xBF]);
    expect(csv.substring(1).trimRight().split('\n'), [
      'Typ;Datum;Beginn;Ende;Dauer (min);Kategorie;Notiz;Aufgabe',
      'Zeiteintrag;05.01.2026;08:00;09:00;60;Elterngespräche;Rückruf;'
          '"Müller; 10b"',
    ]);
  });
}
