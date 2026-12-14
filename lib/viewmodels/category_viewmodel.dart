import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';

class CategoryViewModel extends AsyncNotifier<List<Category>> {
  @override
  Future<List<Category>> build() async {
    return ref.watch(dbProvider).categoryDao.getAll();
  }

  AppDatabase get _db => ref.read(dbProvider);

  Future<void> add({
    required String name,
    required int colorValue,
    required String iconName,
  }) async {
    final all = await _db.categoryDao.getAll();
    await _db.categoryDao.insertCategory(
      CategoriesCompanion(
        name: Value(name),
        colorValue: Value(colorValue),
        iconName: Value(iconName),
        sortOrder: Value(all.length),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> rename(int id, String newName) async {
    final all = await _db.categoryDao.getAll();
    final cat = all.firstWhere((c) => c.id == id);
    await _db.categoryDao.updateCategory(
      cat.copyWith(name: newName),
    );
    ref.invalidateSelf();
  }

  Future<void> edit({
    required Category original,
    required String name,
    required int colorValue,
    required String iconName,
  }) async {
    await _db.categoryDao.updateCategory(
      original.copyWith(
        name: name,
        colorValue: colorValue,
        iconName: iconName,
      ),
    );
    ref.invalidateSelf();
  }

  /// Number of time entries referencing this category. Deletion is blocked
  /// while > 0 because entries reference categories with ON DELETE RESTRICT.
  Future<int> entryCount(int id) => _db.entryDao.countForCategory(id);

  Future<void> delete(int id) async {
    await _db.categoryDao.deleteById(id);
    ref.invalidateSelf();
  }

  /// Reassigns all entries from [fromId] to [toId], then deletes [fromId].
  Future<void> reassignAndDelete(int fromId, int toId) async {
    await _db.entryDao.reassignCategory(fromId, toId);
    await _db.categoryDao.deleteById(fromId);
    ref.invalidateSelf();
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    final all = await _db.categoryDao.getAll();
    final reordered = List<Category>.from(all);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);
    for (var i = 0; i < reordered.length; i++) {
      await _db.categoryDao.updateCategory(reordered[i].copyWith(sortOrder: i));
    }
    ref.invalidateSelf();
  }
}

final categoryProvider =
    AsyncNotifierProvider<CategoryViewModel, List<Category>>(
  CategoryViewModel.new,
);
