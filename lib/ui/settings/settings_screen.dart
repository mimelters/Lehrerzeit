import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../core/nfc_service.dart';
import '../../core/public_holidays.dart';
import '../../data/database.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../../viewmodels/settings_viewmodel.dart';
import 'category_editor_sheet.dart';
import 'nfc_tokens_screen.dart';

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
            const _NfcTile(),
            const Divider(height: 1),
            const _BundeslandTile(),
            const Divider(height: 1),
            const _CategoryPresetTile(),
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
            const Divider(height: 1),
            const _VersionTile(),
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
      final allCats = ref.read(categoryProvider).value ?? [];
      final others = allCats.where((c) => c.id != category.id).toList();
      if (!context.mounted) return;

      final target = await showDialog<Category>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Einträge umbuchen'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '„${category.name}" hat $count '
                '${count == 1 ? 'Buchung' : 'Buchungen'}. '
                'Auf welche Kategorie sollen sie umgebucht werden?',
              ),
              const SizedBox(height: 12),
              if (others.isEmpty)
                const Text('Keine andere Kategorie vorhanden.')
              else
                ...others.map((cat) {
                  final color = Color(cat.colorValue);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: color.withValues(alpha: 0.15),
                      child: Icon(categoryIconData(cat.iconName),
                          color: color, size: 16),
                    ),
                    title: Text(cat.name),
                    onTap: () => Navigator.pop(ctx, cat),
                  );
                }),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen'),
            ),
          ],
        ),
      );
      if (target == null || !context.mounted) return;

      await ref
          .read(categoryProvider.notifier)
          .reassignAndDelete(category.id, target.id);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$count ${count == 1 ? 'Buchung' : 'Buchungen'} nach '
              '„${target.name}" umgebucht.',
            ),
          ),
        );
      }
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

class _CategoryPresetTile extends ConsumerWidget {
  const _CategoryPresetTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final preset = ref.watch(categoryPresetProvider).value ??
        CategoryPreset.lehrer;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primary.withValues(alpha: 0.15),
        child: Icon(Icons.category_outlined, color: scheme.primary),
      ),
      title: const Text('Kategorie-Vorlage'),
      subtitle: Text(
        preset == CategoryPreset.sapEducation ? 'SAP Education' : 'Lehrer',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _pick(context, ref, preset),
    );
  }

  Future<void> _pick(
      BuildContext context, WidgetRef ref, CategoryPreset current) async {
    final picked = await showDialog<CategoryPreset>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Kategorie-Vorlage wählen'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Bestehende Kategorien ohne Buchungen werden ersetzt. '
              'Kategorien mit Buchungen bleiben erhalten.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, CategoryPreset.lehrer),
            child: Row(
              children: [
                const Expanded(child: Text('Lehrer')),
                if (current == CategoryPreset.lehrer)
                  Icon(Icons.check,
                      color: Theme.of(ctx).colorScheme.primary, size: 20),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, CategoryPreset.sapEducation),
            child: Row(
              children: [
                const Expanded(child: Text('SAP Education')),
                if (current == CategoryPreset.sapEducation)
                  Icon(Icons.check,
                      color: Theme.of(ctx).colorScheme.primary, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null || picked == current) return;
    if (!context.mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vorlage wechseln?'),
        content: Text(
          'Kategorie-Vorlage auf '
          '"${picked == CategoryPreset.sapEducation ? 'SAP Education' : 'Lehrer'}" '
          'wechseln? Kategorien ohne Buchungen werden ersetzt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Wechseln'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(categoryPresetProvider.notifier).set(picked);
    }
  }
}

class _NfcTile extends ConsumerWidget {
  const _NfcTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final nfcAsync = ref.watch(nfcAvailableProvider);

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primary.withValues(alpha: 0.15),
        child: Icon(Icons.nfc, color: scheme.primary),
      ),
      title: const Text('NFC-Tags'),
      subtitle: Text(
        nfcAsync.when(
          data: (ok) => ok ? 'Tags für Kategorien registrieren' : 'NFC nicht verfügbar',
          loading: () => '…',
          error: (err, stack) => 'NFC nicht verfügbar',
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NfcTokensScreen()),
      ),
    );
  }
}

class _BundeslandTile extends ConsumerWidget {
  const _BundeslandTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final land = ref.watch(bundeslandProvider).value;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primary.withValues(alpha: 0.15),
        child: Icon(Icons.map_outlined, color: scheme.primary),
      ),
      title: const Text('Bundesland'),
      subtitle: Text(land?.label ?? 'Nicht festgelegt'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _pick(context, ref, land),
    );
  }

  Future<void> _pick(
      BuildContext context, WidgetRef ref, Bundesland? current) async {
    final picked = await showModalBottomSheet<Bundesland?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BundeslandPicker(current: current),
    );
    if (picked != null) {
      await ref.read(bundeslandProvider.notifier).set(picked);
    }
  }
}

class _BundeslandPicker extends StatelessWidget {
  final Bundesland? current;
  const _BundeslandPicker({this.current});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (_, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Text('Bundesland wählen',
                    style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                if (current != null)
                  TextButton(
                    onPressed: () => Navigator.pop(context, null),
                    child: const Text('Löschen'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: controller,
              children: Bundesland.values
                  .map((b) => ListTile(
                        title: Text(b.label),
                        trailing: b == current
                            ? Icon(Icons.check,
                                color: Theme.of(context).colorScheme.primary)
                            : null,
                        onTap: () => Navigator.pop(context, b),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _VersionTile extends StatefulWidget {
  const _VersionTile();

  @override
  State<_VersionTile> createState() => _VersionTileState();
}

class _VersionTileState extends State<_VersionTile> {
  String? _version;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = '${info.version} (${info.buildNumber})');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(
        'Version ${_version ?? '…'}',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
