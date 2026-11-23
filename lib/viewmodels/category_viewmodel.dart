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

  Future<void> delete(int id) async {
    await _db.categoryDao.deleteById(id);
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
