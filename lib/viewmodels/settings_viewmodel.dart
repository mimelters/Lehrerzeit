import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';

/// Key under which the weekly target (in hours, as a decimal) is stored
/// in the key/value [AppSettings] table.
const weeklyTargetHoursKey = 'weekly_target_hours';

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
