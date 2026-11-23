import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/daos/entry_dao.dart';
import 'settings_viewmodel.dart';

enum ReportPeriod { week, month }

class ReportSelection {
  final ReportPeriod period;

  /// Any date inside the period being viewed. Normalised per period.
  final DateTime anchor;

  const ReportSelection({required this.period, required this.anchor});

  ReportSelection copyWith({ReportPeriod? period, DateTime? anchor}) =>
      ReportSelection(
        period: period ?? this.period,
        anchor: anchor ?? this.anchor,
      );
}

class Bucket {
  final String label;
  final Duration duration;
  const Bucket(this.label, this.duration);
}

class CategorySlice {
  final Category category;
  final Duration duration;
  const CategorySlice(this.category, this.duration);
}

class ReportData {
  final String title;
  final Duration total;
  final Duration previousTotal;
  final Duration avgPerActiveDay;
  final List<CategorySlice> byCategory; // sorted desc
  final List<Bucket> buckets;

  /// Target working time for this period, scaled from the weekly target.
  /// `null` when no weekly target is configured.
  final Duration? targetDuration;

  const ReportData({
    required this.title,
    required this.total,
    required this.previousTotal,
    required this.avgPerActiveDay,
    required this.byCategory,
    required this.buckets,
    this.targetDuration,
  });

  Duration get delta => total - previousTotal;
  bool get hasData => total > Duration.zero;

  /// Fraction of the target reached (0.0–…); `null` when no target is set.
  double? get targetFraction {
    final t = targetDuration;
    if (t == null || t.inSeconds == 0) return null;
    return total.inSeconds / t.inSeconds;
  }
}

/// Monday 00:00 of the week containing [d].
DateTime mondayOf(DateTime d) {
  final midnight = DateTime(d.year, d.month, d.day);
  return midnight.subtract(Duration(days: midnight.weekday - 1));
}

final reportSelectionProvider =
    NotifierProvider<ReportSelectionNotifier, ReportSelection>(
  ReportSelectionNotifier.new,
);

class ReportSelectionNotifier extends Notifier<ReportSelection> {
  @override
  ReportSelection build() =>
      ReportSelection(period: ReportPeriod.week, anchor: DateTime.now());

  void setPeriod(ReportPeriod p) => state = state.copyWith(period: p);

  void previous() => state = state.copyWith(anchor: _shift(-1));
  void next() => state = state.copyWith(anchor: _shift(1));

  DateTime _shift(int dir) {
    final a = state.anchor;
    if (state.period == ReportPeriod.week) {
      return a.add(Duration(days: 7 * dir));
    }
    return DateTime(a.year, a.month + dir, 1);
  }
}

final reportDataProvider = FutureProvider<ReportData>((ref) async {
  final sel = ref.watch(reportSelectionProvider);
  final dao = ref.watch(dbProvider).entryDao;
  final targetHours = await ref.watch(weeklyTargetProvider.future);

  if (sel.period == ReportPeriod.week) {
    return _buildWeek(dao, sel.anchor, await _categoryIndex(ref), targetHours);
  }
  return _buildMonth(dao, sel.anchor, await _categoryIndex(ref), targetHours);
});

Future<Map<int, Category>> _categoryIndex(Ref ref) async {
  final cats = await ref.watch(dbProvider).categoryDao.getAll();
  return {for (final c in cats) c.id: c};
}

const _weekdayLabels = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _monthNames = [
  'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni',
  'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember',
];

Future<ReportData> _buildWeek(
  EntryDao dao,
  DateTime anchor,
  Map<int, Category> cats,
  double? targetHours,
) async {
  final start = mondayOf(anchor);
  final prevStart = start.subtract(const Duration(days: 7));
  final current = await dao.getForWeek(start);
  final previous = await dao.getForWeek(prevStart);

  final buckets = List.generate(7, (i) {
    final dayTotal = current
        .where((e) => e.startTime.weekday == i + 1)
        .fold(Duration.zero, (s, e) => s + _dur(e));
    return Bucket(_weekdayLabels[i], dayTotal);
  });

  final end = start.add(const Duration(days: 6));
  final title = '${start.day}.${start.month}.–${end.day}.${end.month}.${end.year}';

  return ReportData(
    title: title,
    total: _sum(current),
    previousTotal: _sum(previous),
    avgPerActiveDay: _avgPerActiveDay(current),
    byCategory: _byCategory(current, cats),
    buckets: buckets,
    targetDuration: _hoursToDuration(targetHours),
  );
}

Future<ReportData> _buildMonth(
  EntryDao dao,
  DateTime anchor,
  Map<int, Category> cats,
  double? targetHours,
) async {
  final year = anchor.year;
  final month = anchor.month;
  final prev = DateTime(year, month - 1, 1);
  final current = await dao.getForMonth(year, month);
  final previous = await dao.getForMonth(prev.year, prev.month);

  final daysInMonth = DateTime(year, month + 1, 0).day;
  final buckets = List.generate(daysInMonth, (i) {
    final day = i + 1;
    final dayTotal = current
        .where((e) => e.startTime.day == day)
        .fold(Duration.zero, (s, e) => s + _dur(e));
    // Label only every 5th day to avoid clutter.
    final label = (day == 1 || day % 5 == 0) ? '$day' : '';
    return Bucket(label, dayTotal);
  });

  // Monthly target = weekly target scaled by the number of weeks in the month.
  final monthlyTarget =
      targetHours == null ? null : targetHours * daysInMonth / 7.0;

  return ReportData(
    title: '${_monthNames[month - 1]} $year',
    total: _sum(current),
    previousTotal: _sum(previous),
    avgPerActiveDay: _avgPerActiveDay(current),
    byCategory: _byCategory(current, cats),
    buckets: buckets,
    targetDuration: _hoursToDuration(monthlyTarget),
  );
}

Duration? _hoursToDuration(double? hours) =>
    hours == null ? null : Duration(minutes: (hours * 60).round());

Duration _dur(TimeEntry e) => Duration(seconds: e.durationSeconds ?? 0);
Duration _sum(List<TimeEntry> es) =>
    es.fold(Duration.zero, (s, e) => s + _dur(e));

Duration _avgPerActiveDay(List<TimeEntry> es) {
  if (es.isEmpty) return Duration.zero;
  final days = es
      .map((e) => DateTime(
          e.startTime.year, e.startTime.month, e.startTime.day))
      .toSet();
  if (days.isEmpty) return Duration.zero;
  return Duration(seconds: _sum(es).inSeconds ~/ days.length);
}

List<CategorySlice> _byCategory(
  List<TimeEntry> es,
  Map<int, Category> cats,
) {
  final map = <int, Duration>{};
  for (final e in es) {
    map[e.categoryId] = (map[e.categoryId] ?? Duration.zero) + _dur(e);
  }
  final slices = map.entries
      .where((m) => cats.containsKey(m.key))
      .map((m) => CategorySlice(cats[m.key]!, m.value))
      .toList()
    ..sort((a, b) => b.duration.compareTo(a.duration));
  return slices;
}
