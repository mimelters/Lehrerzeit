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

// Default categories seeded on first launch.
// Colors are Material color values; icons are Material symbol names.
const _defaultCategories = [
  (name: 'Unterricht',               color: 0xFF1565C0, icon: 'school'),
  (name: 'Unterrichtsvorbereitung',  color: 0xFF0277BD, icon: 'menu_book'),
  (name: 'Korrekturen',              color: 0xFF6A1B9A, icon: 'edit_note'),
  (name: 'Klassenleitung',           color: 0xFF2E7D32, icon: 'groups'),
  (name: 'Konferenzen',              color: 0xFFE65100, icon: 'people'),
  (name: 'Elterngespräche',          color: 0xFF00695C, icon: 'family_restroom'),
  (name: 'Verwaltung',               color: 0xFF4E342E, icon: 'folder'),
  (name: 'Fortbildung',              color: 0xFF558B2F, icon: 'auto_stories'),
  (name: 'Koordination Inklusion',   color: 0xFF6D4C41, icon: 'diversity_3'),
  (name: 'Sonstiges',                color: 0xFF546E7A, icon: 'label'),
];

@DriftDatabase(
  tables: [Categories, TimeEntries, AppSettings],
  daos: [CategoryDao, EntryDao, SettingsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
      );

  Future<void> _seedCategories() async {
    for (var i = 0; i < _defaultCategories.length; i++) {
      final c = _defaultCategories[i];
      await categoryDao.insertCategory(
        CategoriesCompanion(
          name: Value(c.name),
          colorValue: Value(c.color),
          iconName: Value(c.icon),
          sortOrder: Value(i),
          isDefault: const Value(true),
        ),
      );
    }
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'lehrerzeit');
  }
}

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
