import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/public_holidays.dart';
import '../data/database.dart';
import 'category_viewmodel.dart';

/// Key under which the weekly target (in hours, as a decimal) is stored
/// in the key/value [AppSettings] table.
const weeklyTargetHoursKey = 'weekly_target_hours';
const bundeslandKey = 'bundesland';
const categoryPresetKey = 'category_preset';

/// The teacher's weekly working-time target in hours, or `null` if unset.
class WeeklyTargetViewModel extends AsyncNotifier<double?> {
  @override
  Future<double?> build() async {
    final raw =
        await ref.watch(dbProvider).settingsDao.get(weeklyTargetHoursKey);
    if (raw == null || raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  /// Persists [hours] (pass `null` to clear the target). Values are clamped to
  /// a sane range so a stray input can't corrupt later Soll/Ist math.
  Future<void> setHours(double? hours) async {
    final dao = ref.read(dbProvider).settingsDao;
    if (hours == null || hours <= 0) {
      await dao.remove(weeklyTargetHoursKey);
    } else {
      final clamped = hours.clamp(0.0, 168.0);
      await dao.set(weeklyTargetHoursKey, clamped.toString());
    }
    ref.invalidateSelf();
  }
}

final weeklyTargetProvider =
    AsyncNotifierProvider<WeeklyTargetViewModel, double?>(
  WeeklyTargetViewModel.new,
);

class BundeslandViewModel extends AsyncNotifier<Bundesland?> {
  @override
  Future<Bundesland?> build() async {
    final raw = await ref.watch(dbProvider).settingsDao.get(bundeslandKey);
    if (raw == null) return null;
    try {
      return Bundesland.values.firstWhere((b) => b.name == raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> set(Bundesland? land) async {
    final dao = ref.read(dbProvider).settingsDao;
    if (land == null) {
      await dao.remove(bundeslandKey);
    } else {
      await dao.set(bundeslandKey, land.name);
    }
    ref.invalidateSelf();
  }
}

final bundeslandProvider =
    AsyncNotifierProvider<BundeslandViewModel, Bundesland?>(
  BundeslandViewModel.new,
);

class CategoryPresetViewModel extends AsyncNotifier<CategoryPreset> {
  @override
  Future<CategoryPreset> build() async {
    final raw =
        await ref.watch(dbProvider).settingsDao.get(categoryPresetKey);
    if (raw == CategoryPreset.sapEducation.name) {
      return CategoryPreset.sapEducation;
    }
    return CategoryPreset.lehrer;
  }

  Future<void> set(CategoryPreset preset) async {
    final db = ref.read(dbProvider);
    await db.settingsDao.set(categoryPresetKey, preset.name);
    await db.resetCategoriesToPreset(preset);
    ref.invalidateSelf();
    ref.invalidate(categoryProvider);
  }
}

final categoryPresetProvider =
    AsyncNotifierProvider<CategoryPresetViewModel, CategoryPreset>(
  CategoryPresetViewModel.new,
);
