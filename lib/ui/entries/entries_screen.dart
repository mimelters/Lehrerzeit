import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../data/daos/entry_dao.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../../viewmodels/entry_viewmodel.dart';
import 'manual_entry_sheet.dart';

class EntriesScreen extends ConsumerWidget {
  const EntriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(entriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Einträge')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nachtragen'),
      ),
      body: entriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
        data: (entries) {
          if (entries.isEmpty) {
            return const _EmptyState();
          }
          final groups = _groupByDay(entries);
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: groups.length,
            itemBuilder: (context, i) => _DaySection(group: groups[i]),
          );
        },
      ),
    );
  }

  Future<void> _openSheet(BuildContext context, WidgetRef ref) async {
    final cats = ref.read(categoryProvider).value ?? [];
    if (cats.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ManualEntrySheet(categories: cats),
    );
  }

  List<_DayGroup> _groupByDay(List<EntryWithCategory> entries) {
    final map = <DateTime, List<EntryWithCategory>>{};
    for (final e in entries) {
      final key = dayKey(e.entry.startTime);
      map.putIfAbsent(key, () => []).add(e);
    }
    final groups = map.entries
        .map((m) => _DayGroup(day: m.key, items: m.value))
        .toList()
      ..sort((a, b) => b.day.compareTo(a.day));
    return groups;
  }
}

class _DayGroup {
  final DateTime day;
  final List<EntryWithCategory> items;
  _DayGroup({required this.day, required this.items});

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
