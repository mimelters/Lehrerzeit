import 'package:drift/drift.dart';

import 'categories.dart';

/// A concrete piece of work inside a category, e.g. "LK1 Klausur 1" in
/// "Korrekturen".
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.restrict)();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  DateTimeColumn get dueDate => dateTime().nullable()();
  // Number of items to work through (e.g. 28 exams); null = not counted.
  IntColumn get totalCount => integer().nullable()();
  IntColumn get doneCount => integer().withDefault(const Constant(0))();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
}
