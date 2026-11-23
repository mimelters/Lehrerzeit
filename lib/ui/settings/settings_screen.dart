import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../data/database.dart';
import '../../viewmodels/category_viewmodel.dart';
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
