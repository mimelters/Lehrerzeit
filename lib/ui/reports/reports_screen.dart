import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../viewmodels/report_viewmodel.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(reportSelectionProvider);
    final dataAsync = ref.watch(reportDataProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Auswertung')),
      body: Column(
        children: [
          _PeriodToggle(period: sel.period),
          _PeriodNav(
            title: dataAsync.value?.title ?? '',
          ),
          const Divider(height: 1),
          Expanded(
            child: dataAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Fehler: $e')),
              data: (data) =>
                  data.hasData ? _Report(data: data) : const _Empty(),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodToggle extends ConsumerWidget {
  final ReportPeriod period;
  const _PeriodToggle({required this.period});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: SegmentedButton<ReportPeriod>(
        segments: const [
          ButtonSegment(value: ReportPeriod.week, label: Text('Woche')),
          ButtonSegment(value: ReportPeriod.month, label: Text('Monat')),
        ],
        selected: {period},
        onSelectionChanged: (s) =>
            ref.read(reportSelectionProvider.notifier).setPeriod(s.first),
      ),
    );
  }
}

class _PeriodNav extends ConsumerWidget {
  final String title;
  const _PeriodNav({required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(reportSelectionProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: notifier.previous,
          ),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: notifier.next,
          ),
        ],
      ),
    );
  }
}

class _Report extends StatelessWidget {
  final ReportData data;
  const _Report({required this.data});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _StatRow(data: data),
        if (data.targetDuration != null) ...[
          const SizedBox(height: 12),
          _TargetCard(data: data),
        ],
        const SizedBox(height: 24),
        _SectionTitle('Verteilung'),
        const SizedBox(height: 12),
        _DistributionChart(buckets: data.buckets),
        const SizedBox(height: 28),
        _SectionTitle('Nach Tätigkeit'),
        const SizedBox(height: 12),
        _CategoryBars(slices: data.byCategory, total: data.total),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  final ReportData data;
  const _TargetCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = data.targetDuration!;
    final frac = data.targetFraction ?? 0.0;
    final reached = frac >= 1.0;

    final remaining = target - data.total;
    final over = data.total - target;

    // Reached is positive/green; still-open is neutral primary. Always paired
    // with text + icon, never colour alone.
    final barColor = reached ? Colors.green.shade700 : scheme.primary;
    final pct = (frac * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                reached ? Icons.check_circle : Icons.flag_outlined,
                size: 18,
                color: reached ? Colors.green.shade700 : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Soll / Ist',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
              Text(
                '$pct%',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700, color: barColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: frac.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: scheme.primary.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            reached
                ? '${formatDuration(data.total)} von ${formatDuration(target)}'
                    ' · ${formatDuration(over)} über dem Soll'
                : '${formatDuration(data.total)} von ${formatDuration(target)}'
                    ' · noch ${formatDuration(remaining)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final ReportData data;
  const _StatRow({required this.data});
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Gesamt',
            value: formatDuration(data.total),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatTile(
            label: 'Ø / Tag',
            value: formatDuration(data.avgPerActiveDay),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: _DeltaTile(delta: data.delta)),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _DeltaTile extends StatelessWidget {
  final Duration delta;
  const _DeltaTile({required this.delta});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUp = delta.inSeconds >= 0;
    // Status-like color, but always paired with an icon + sign (never color alone).
    final color = isUp ? Colors.green.shade700 : Colors.red.shade700;
    final sign = isUp ? '+' : '−';
    final abs = Duration(seconds: delta.inSeconds.abs());

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(isUp ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 16, color: color),
              const SizedBox(width: 2),
              Flexible(
                child: Text(
                  '$sign${formatDuration(abs)}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'vs. Vorperiode',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _DistributionChart extends StatelessWidget {
  final List<Bucket> buckets;
  const _DistributionChart({required this.buckets});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxSecs = buckets.fold<int>(
        0, (m, b) => b.duration.inSeconds > m ? b.duration.inSeconds : m);
    const chartHeight = 130.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: chartHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: buckets.map((b) {
              final frac =
                  maxSecs == 0 ? 0.0 : b.duration.inSeconds / maxSecs;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Single hue; magnitude only, so no legend needed.
                      Container(
                        height: (chartHeight - 4) * frac,
                        decoration: BoxDecoration(
                          color: b.duration > Duration.zero
                              ? scheme.primary
                              : scheme.primary.withValues(alpha: 0.15),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 4),
        // Recessive baseline.
        Container(height: 1, color: scheme.outlineVariant),
        const SizedBox(height: 4),
        Row(
          children: buckets
              .map((b) => Expanded(
                    child: Text(
                      b.label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

class _CategoryBars extends StatelessWidget {
  final List<CategorySlice> slices;
  final Duration total;
  const _CategoryBars({required this.slices, required this.total});

  @override
  Widget build(BuildContext context) {
    final maxSecs = slices.isEmpty ? 0 : slices.first.duration.inSeconds;
    return Column(
      children: slices.map((s) {
        final color = Color(s.category.colorValue);
        final frac = maxSecs == 0 ? 0.0 : s.duration.inSeconds / maxSecs;
        final pct = total.inSeconds == 0
            ? 0
            : (s.duration.inSeconds * 100 / total.inSeconds).round();
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(categoryIconData(s.category.iconName),
                      size: 15, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.category.name,
                      style: Theme.of(context).textTheme.bodyMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${formatDuration(s.duration)}  ·  $pct%',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: frac,
                  minHeight: 8,
                  backgroundColor: color.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bar_chart, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            'Keine Daten in diesem Zeitraum',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}
