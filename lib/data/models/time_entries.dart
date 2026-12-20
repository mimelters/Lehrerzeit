import 'package:drift/drift.dart';

import 'categories.dart';
import 'tasks.dart';

class TimeEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.restrict)();
  // Optional task within the category.
  IntColumn get taskId => integer()
      .nullable()
      .references(Tasks, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  TextColumn get note => text().nullable()();
  // 'auto' = timer, 'manual' = manually entered
  TextColumn get entryType =>
      text().withDefault(const Constant('auto'))();
  BoolColumn get isRunning => boolean().withDefault(const Constant(false))();
}
