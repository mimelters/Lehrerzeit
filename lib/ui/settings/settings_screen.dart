import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../../viewmodels/settings_viewmodel.dart';
import 'category_editor_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('Kategorie'),
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
        data: (cats) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _WeeklyTargetTile(),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Kategorien',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Halten und ziehen zum Sortieren. Tippen zum Bearbeiten.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: cats.length,
                onReorderItem: (oldIndex, newIndex) {
                  ref
                      .read(categoryProvider.notifier)
                      .reorder(oldIndex, newIndex);
                },
                itemBuilder: (context, i) => _CategoryRow(
                  key: ValueKey(cats[i].id),
                  category: cats[i],
                  index: i,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _openEditor(BuildContext context,
      {Category? existing}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CategoryEditorSheet(existing: existing),
    );
  }
}

class _WeeklyTargetTile extends ConsumerWidget {
  const _WeeklyTargetTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final targetAsync = ref.watch(weeklyTargetProvider);
    final hours = targetAsync.value;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primary.withValues(alpha: 0.15),
        child: Icon(Icons.timelapse, color: scheme.primary),
      ),
      title: const Text('Wochenstunden (Soll)'),
      subtitle: Text(
        hours == null
            ? 'Nicht festgelegt'
            : '${formatHours(hours)} pro Woche',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _editWeeklyTarget(context, ref, hours),
    );
  }

  Future<void> _editWeeklyTarget(
    BuildContext context,
    WidgetRef ref,
    double? current,
  ) async {
    final controller = TextEditingController(
      text: current == null
          ? ''
          : (current == current.roundToDouble()
              ? current.toStringAsFixed(0)
              : current.toStringAsFixed(1).replaceAll('.', ',')),
    );

    final result = await showDialog<double?>(
      context: context,
      builder: (ctx) {
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: const Text('Wochenstunden (Soll)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Wie viele Stunden sollst du pro Woche arbeiten? '
                  'Wird in der Auswertung als Soll/Ist-Vergleich genutzt.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Stunden pro Woche',
                    suffixText: 'h',
                    errorText: errorText,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              if (current != null)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, -1.0),
                  child: const Text('Löschen'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () {
                  final parsed = parseHours(controller.text);
                  if (parsed == null || parsed <= 0 || parsed > 168) {
                    setState(() => errorText = 'Bitte 1–168 Stunden eingeben');
                    return;
                  }
                  Navigator.pop(ctx, parsed);
                },
                child: const Text('Speichern'),
              ),
            ],
          ),
        );
      },
    );

    if (result == null) return; // cancelled
    // -1 is the sentinel for "clear the target".
    await ref
        .read(weeklyTargetProvider.notifier)
        .setHours(result < 0 ? null : result);
  }
}

class _CategoryRow extends ConsumerWidget {
  final Category category;
  final int index;
  const _CategoryRow({super.key, required this.category, required this.index});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Color(category.colorValue);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(categoryIconData(category.iconName), color: color),
      ),
      title: Text(category.name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, ref),
          ),
          ReorderableDragStartListener(
            index: index,
            child: const Icon(Icons.drag_handle),
          ),
        ],
      ),
      onTap: () => SettingsScreen._openEditor(context, existing: category),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final count = await ref.read(categoryProvider.notifier).entryCount(
          category.id,
        );
    if (!context.mounted) return;

    if (count > 0) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kann nicht gelöscht werden'),
          content: Text(
            '„${category.name}" wird von $count '
            '${count == 1 ? 'Buchung' : 'Buchungen'} verwendet. '
            'Bitte zuerst diese Einträge löschen oder umbuchen.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kategorie löschen?'),
        content: Text('„${category.name}" wird dauerhaft entfernt.'),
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
    if (confirm == true) {
      await ref.read(categoryProvider.notifier).delete(category.id);
    }
  }
}
