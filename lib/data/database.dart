import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'daos/absence_dao.dart';
import 'daos/category_dao.dart';
import 'daos/entry_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/nfc_token_dao.dart';
import 'daos/task_dao.dart';
import 'models/absence_days.dart';
import 'models/categories.dart';
import 'models/nfc_tokens.dart';
import 'models/tasks.dart';
import 'models/time_entries.dart';
import 'models/app_settings.dart';

part 'database.g.dart';

// The names are stored in the app settings, so renaming a value would reset
// the choice of existing users.
enum CategoryPreset { lehrer, sapEducation, studierende }

typedef _CategorySeed = ({String name, int color, String icon});

// Default categories seeded on first launch.
// Colors are Material color values; icons are Material symbol names.
const List<_CategorySeed> _lehrerCategories = [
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

const List<_CategorySeed> _sapEducationCategories = [
  (name: 'E-Mails',                            color: 0xFF1565C0, icon: 'email'),
  (name: 'Kursentwicklung',                    color: 0xFF6A1B9A, icon: 'design_services'),
  (name: 'Teammeeting',                        color: 0xFF2E7D32, icon: 'groups'),
  (name: 'Call',                               color: 0xFF00695C, icon: 'call'),
  (name: 'Fortbildung',                        color: 0xFF558B2F, icon: 'auto_stories'),
  (name: 'Mandatory Schulung',                 color: 0xFFE65100, icon: 'assignment'),
  (name: 'Schulung halten',                    color: 0xFF0277BD, icon: 'school'),
  (name: 'Schulung Vor-/Nachbereiten',         color: 0xFF4E342E, icon: 'menu_book'),
  (name: 'Live Class Session entwickeln',      color: 0xFF00838F, icon: 'edit_note'),
  (name: 'Live Class halten',                  color: 0xFF283593, icon: 'live_tv'),
  (name: 'Live Class Vor-/Nachbereiten',       color: 0xFF6D4C41, icon: 'playlist_add_check'),
];

const List<_CategorySeed> _studierendeCategories = [
  (name: 'Vorlesung',            color: 0xFF1565C0, icon: 'school'),
  (name: 'Seminar',              color: 0xFF0277BD, icon: 'people'),
  (name: 'Selbststudium',        color: 0xFF00695C, icon: 'menu_book'),
  (name: 'Hausarbeit',           color: 0xFF6A1B9A, icon: 'edit_note'),
  (name: 'Prüfungsvorbereitung', color: 0xFFE65100, icon: 'auto_stories'),
  (name: 'Gruppenarbeit',        color: 0xFF2E7D32, icon: 'groups'),
  (name: 'Praktikum',            color: 0xFF6D4C41, icon: 'science'),
  (name: 'Sonstiges',            color: 0xFF546E7A, icon: 'label'),
];

const _defaultCategories = _lehrerCategories;

@DriftDatabase(
  tables: [Categories, Tasks, TimeEntries, AppSettings, AbsenceDays, NfcTokens],
  daos: [CategoryDao, TaskDao, EntryDao, SettingsDao, AbsenceDao, NfcTokenDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(absenceDays);
          }
          if (from < 3) {
            await m.createTable(nfcTokens);
          }
          if (from < 4) {
            await m.createTable(tasks);
            await m.addColumn(timeEntries, timeEntries.taskId);
          }
        },
      );

  Future<void> _seedCategories() async {
    await _seedFromList(_defaultCategories);
  }

  Future<void> _seedFromList(List<_CategorySeed> seeds) async {
    final existing = await categoryDao.getAll();
    final existingNames = {for (final c in existing) c.name.toLowerCase()};
    final baseOrder = existing.length;
    var inserted = 0;
    for (var i = 0; i < seeds.length; i++) {
      final c = seeds[i];
      if (existingNames.contains(c.name.toLowerCase())) continue;
      await categoryDao.insertCategory(
        CategoriesCompanion(
          name: Value(c.name),
          colorValue: Value(c.color),
          iconName: Value(c.icon),
          sortOrder: Value(baseOrder + inserted),
          isDefault: const Value(true),
        ),
      );
      inserted++;
    }
  }

  /// Deletes all default categories that have neither time entries nor tasks
  /// and re-seeds from the given [preset]. Categories in use are left untouched.
  Future<void> resetCategoriesToPreset(CategoryPreset preset) async {
    final seeds = switch (preset) {
      CategoryPreset.lehrer => _lehrerCategories,
      CategoryPreset.sapEducation => _sapEducationCategories,
      CategoryPreset.studierende => _studierendeCategories,
    };
    // Remove only default (seed) categories that are unused.
    final all = await categoryDao.getAll();
    for (final cat in all) {
      if (cat.isDefault) {
        final used = await entryDao.countForCategory(cat.id) +
            await taskDao.countForCategory(cat.id);
        if (used == 0) await categoryDao.deleteById(cat.id);
      }
    }
    await _seedFromList(seeds);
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
