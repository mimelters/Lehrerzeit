import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/csv_export.dart';
import '../../core/ical_export.dart';
import '../../core/formatters.dart';
import '../../data/daos/entry_dao.dart';
import '../../data/database.dart';
import '../../viewmodels/absence_viewmodel.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../../viewmodels/entry_viewmodel.dart';
import 'absence_entry_sheet.dart';
import 'manual_entry_sheet.dart';

class EntriesScreen extends ConsumerWidget {
  const EntriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(entriesProvider);
    final absencesAsync = ref.watch(absenceStreamProvider);
    final csvKey = GlobalKey();
    final icalKey = GlobalKey();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Einträge'),
        actions: [
          IconButton(
            key: icalKey,
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Als iCal exportieren',
            onPressed: () => _exportIcal(context, ref, icalKey),
          ),
          IconButton(
            key: csvKey,
            icon: const Icon(Icons.upload_file_outlined),
            tooltip: 'Als CSV exportieren',
            onPressed: () => _exportCsv(context, ref, csvKey),
          ),
        ],
      ),
      floatingActionButton: _AddMenu(
        onAddEntry: () => _openEntrySheet(context, ref),
        onAddAbsence: () => _openAbsenceSheet(context),
      ),
      body: entriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
        data: (entries) {
          final absences = absencesAsync.value ?? [];
          final groups = _groupByDay(entries, absences);
          if (groups.isEmpty) return const _EmptyState();
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: groups.length,
            itemBuilder: (context, i) => _DaySection(group: groups[i]),
          );
        },
      ),
    );
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref, GlobalKey key) async {
    await _runExport(
      context,
      () {
        final box = key.currentContext?.findRenderObject() as RenderBox?;
        final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
        return ref.read(csvExportProvider).exportEntries(sharePositionOrigin: origin);
      },
      successMessage: 'CSV erfolgreich geteilt',
    );
  }

  Future<void> _exportIcal(BuildContext context, WidgetRef ref, GlobalKey key) async {
    await _runExport(
      context,
      () {
        final box = key.currentContext?.findRenderObject() as RenderBox?;
        final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
        return ref.read(icalExportProvider).exportEntries(sharePositionOrigin: origin);
      },
      successMessage: 'Kalender-Export erfolgreich geteilt',
    );
  }

  Future<void> _runExport(
    BuildContext context,
    Future<String> Function() export, {
    required String successMessage,
  }) async {
    try {
      final status = await export();
      if (!context.mounted) return;
      if (status == 'shared') {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Export fehlgeschlagen: $e')));
    }
  }

  Future<void> _openEntrySheet(BuildContext context, WidgetRef ref) async {
    final cats = ref.read(categoryProvider).value ?? [];
    if (cats.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ManualEntrySheet(categories: cats),
    );
  }

  Future<void> _openAbsenceSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const AbsenceEntrySheet(),
    );
  }

  List<_DayGroup> _groupByDay(
      List<EntryWithCategory> entries, List<AbsenceDay> absences) {
    final map = <DateTime, _DayGroup>{};
    for (final e in entries) {
      final key = dayKey(e.entry.startTime);
      map.putIfAbsent(key, () => _DayGroup(day: key)).items.add(e);
    }
    for (final a in absences) {
      final key = dayKey(a.date);
      map.putIfAbsent(key, () => _DayGroup(day: key)).absence = a;
    }
    return map.values.toList()..sort((a, b) => b.day.compareTo(a.day));
  }
}

class _DayGroup {
  final DateTime day;
  final List<EntryWithCategory> items = [];
  AbsenceDay? absence;
  _DayGroup({required this.day});

  Duration get total => items.fold(
        Duration.zero,
        (sum, e) => sum + Duration(seconds: e.entry.durationSeconds ?? 0),
      );
}

class _DaySection extends StatelessWidget {
  final _DayGroup group;
  const _DaySection({required this.group});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDayHeader(group.day),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              Text(
                formatDuration(group.total),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
              ),
            ],
          ),
        ),
        ...group.items.map((e) => _EntryTile(data: e)),
        if (group.absence != null) _AbsenceTile(absence: group.absence!),
      ],
    );
  }
}

class _EntryTile extends ConsumerWidget {
  final EntryWithCategory data;
  const _EntryTile({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = data.entry;
    final cat = data.category;
    final color = Color(cat.colorValue);
    final duration = Duration(seconds: entry.durationSeconds ?? 0);
    final isManual = entry.entryType == 'manual';

    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red.shade700,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async => _confirmDelete(context),
      onDismissed: (_) =>
          ref.read(manualEntryProvider).delete(entry.id),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(categoryIconData(cat.iconName), color: color, size: 20),
        ),
        title: Row(
          children: [
            Flexible(child: Text(cat.name)),
            if (isManual) ...[
              const SizedBox(width: 6),
              Icon(Icons.edit_calendar,
                  size: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ],
          ],
        ),
        subtitle: Text(
          '${data.task != null ? '${data.task!.name}\n' : ''}'
          '${formatTime(entry.startTime)}–'
          '${entry.endTime != null ? formatTime(entry.endTime!) : '?'}'
          '${entry.note != null && entry.note!.isNotEmpty ? '  ·  ${entry.note}' : ''}',
        ),
        trailing: Text(
          formatDuration(duration),
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        onTap: () => _openEdit(context, ref),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eintrag löschen?'),
        content: const Text('Dieser Eintrag wird dauerhaft entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _openEdit(BuildContext context, WidgetRef ref) async {
    final cats = ref.read(categoryProvider).value ?? [];
    if (cats.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ManualEntrySheet(categories: cats, existing: data.entry),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            'Noch keine Einträge',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Starte eine Tätigkeit oder trage eine nach.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _AbsenceTile extends ConsumerWidget {
  final AbsenceDay absence;
  const _AbsenceTile({required this.absence});

  static const _icons = {
    'sick': Icons.sick_outlined,
    'vacation': Icons.beach_access_outlined,
    'other': Icons.event_outlined,
  };
  static const _labels = {
    'sick': 'Krank',
    'vacation': 'Urlaub',
    'other': 'Sonstiges',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final icon = _icons[absence.absenceType] ?? Icons.event_outlined;
    final label = _labels[absence.absenceType] ?? absence.absenceType;

    return Dismissible(
      key: ValueKey('absence-${absence.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red.shade700,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final result = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Abwesenheit löschen?'),
            content: const Text('Dieser Eintrag wird dauerhaft entfernt.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style:
                    FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
                child: const Text('Löschen'),
              ),
            ],
          ),
        );
        return result ?? false;
      },
      onDismissed: (_) => ref.read(absenceProvider.notifier).delete(absence.id),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.tertiary.withValues(alpha: 0.15),
          child: Icon(icon, color: scheme.tertiary, size: 20),
        ),
        title: Text(label),
        subtitle: absence.note != null ? Text(absence.note!) : null,
        trailing: Text(
          'Ganztägig',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _AddMenu extends StatefulWidget {
  final VoidCallback onAddEntry;
  final VoidCallback onAddAbsence;
  const _AddMenu({required this.onAddEntry, required this.onAddAbsence});

  @override
  State<_AddMenu> createState() => _AddMenuState();
}

class _AddMenuState extends State<_AddMenu> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_open) ...[
          FloatingActionButton.extended(
            heroTag: 'fab_absence',
            onPressed: () {
              setState(() => _open = false);
              widget.onAddAbsence();
            },
            icon: const Icon(Icons.sick_outlined),
            label: const Text('Abwesenheit'),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            heroTag: 'fab_entry',
            onPressed: () {
              setState(() => _open = false);
              widget.onAddEntry();
            },
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Zeit nachtragen'),
          ),
          const SizedBox(height: 8),
        ],
        FloatingActionButton(
          heroTag: 'fab_main',
          onPressed: () => setState(() => _open = !_open),
          child: AnimatedRotation(
            turns: _open ? 0.125 : 0,
            duration: const Duration(milliseconds: 200),
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }
}
