import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'daos/category_dao.dart';
import 'daos/entry_dao.dart';
import 'daos/settings_dao.dart';
import 'models/categories.dart';
import 'models/time_entries.dart';
import 'models/app_settings.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [Categories, TimeEntries, AppSettings],
  daos: [CategoryDao, EntryDao, SettingsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'lehrerzeit');
  }
}

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
