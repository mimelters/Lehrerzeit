import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import 'timer_viewmodel.dart';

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

  /// Number of time entries referencing this category. A category may only be
  /// deleted directly when both this and [taskCount] are 0.
  Future<int> entryCount(int id) => _db.entryDao.countForCategory(id);

  /// Number of tasks (open and completed) in this category.
  Future<int> taskCount(int id) => _db.taskDao.countForCategory(id);

  Future<void> delete(int id) async {
    await _db.categoryDao.deleteById(id);
    ref.invalidateSelf();
  }

  /// Moves all entries and tasks from [fromId] to [toId], then deletes
  /// [fromId].
  Future<void> reassignAndDelete(int fromId, int toId) async {
    await _db.transaction(() async {
      await _db.entryDao.reassignCategory(fromId, toId);
      await _db.taskDao.reassignCategory(fromId, toId);
      await _db.categoryDao.deleteById(fromId);
    });
    ref.invalidateSelf();
    // The running entry may have moved to the other category.
    if (ref.read(timerProvider.exists)) {
      await ref.read(timerProvider.notifier).refresh();
    }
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
