import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/nfc_service.dart';
import '../../data/database.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../../viewmodels/nfc_token_viewmodel.dart';

class NfcTokensScreen extends ConsumerWidget {
  const NfcTokensScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokensAsync = ref.watch(nfcTokenViewModelProvider);
    final nfcAsync = ref.watch(nfcAvailableProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('NFC-Tags')),
      floatingActionButton: nfcAsync.value == true
          ? FloatingActionButton.extended(
              onPressed: () => _registerToken(context, ref),
              icon: const Icon(Icons.nfc),
              label: const Text('Tag registrieren'),
            )
          : null,
      body: tokensAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),        data: (tokens) {
          if (!nfcAsync.value!) {
            return _NfcUnavailable(supported: nfcAsync.value != null);
          }
          if (tokens.isEmpty) {
            return const _EmptyState();
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: tokens.length,
            separatorBuilder: (context, i) => const Divider(height: 1, indent: 72),
            itemBuilder: (_, i) => _TokenTile(item: tokens[i]),
          );
        },
      ),
    );
  }

  Future<void> _registerToken(BuildContext context, WidgetRef ref) async {
    final cats = ref.read(categoryProvider).value ?? [];
    if (cats.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Zuerst eine Kategorie anlegen')),
        );
      }
      return;
    }

    // Step 1: pick category
    final cat = await showModalBottomSheet<Category>(
      context: context,
      builder: (_) => _CategoryPickerSheet(categories: cats),
    );
    if (cat == null || !context.mounted) return;

    // Step 2: scan tag
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('NFC-Tag ans Gerät halten…'),
        duration: Duration(seconds: 20),
      ),
    );

    try {
      final uid =
          await ref.read(nfcServiceProvider).scanOneUid();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      // Step 3: optional label
      final label = await _askLabel(context, cat.name);
      if (!context.mounted) return;

      await ref
          .read(nfcTokenViewModelProvider.notifier)
          .register(uid, cat.id, label);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Tag für „${cat.name}" registriert')),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Scan fehlgeschlagen: $e')),
      );
    }
  }

  Future<String?> _askLabel(
      BuildContext context, String defaultLabel) async {
    final ctrl = TextEditingController(text: defaultLabel);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tag-Name (optional)'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'z. B. „Schreibtisch-Tag"',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Überspringen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
  }
}

class _TokenTile extends ConsumerWidget {
  final NfcTokenWithCategory item;
  const _TokenTile({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Color(item.category.colorValue);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(categoryIconData(item.category.iconName), color: color),
      ),
      title: Text(item.token.label ?? item.category.name),
      subtitle: Text(
        item.category.name,
        style: TextStyle(color: color, fontSize: 12),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _confirmDelete(context, ref),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tag entfernen?'),
        content: Text(
            '„${item.token.label ?? item.category.name}" wird entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700),
            child: const Text('Entfernen'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref
          .read(nfcTokenViewModelProvider.notifier)
          .delete(item.token.uid);
    }
  }
}

class _CategoryPickerSheet extends StatelessWidget {
  final List<Category> categories;
  const _CategoryPickerSheet({required this.categories});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (_, ctrl) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text('Kategorie wählen',
                style: Theme.of(context).textTheme.titleLarge),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: ctrl,
              children: categories
                  .map((cat) => ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              Color(cat.colorValue).withValues(alpha: 0.15),
                          child: Icon(categoryIconData(cat.iconName),
                              color: Color(cat.colorValue)),
                        ),
                        title: Text(cat.name),
                        onTap: () => Navigator.pop(context, cat),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.nfc,
                size: 64,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              'Keine Tags registriert',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Tippe auf „Tag registrieren", um einen NFC-Tag\n'
              'einer Kategorie zuzuweisen.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NfcUnavailable extends StatelessWidget {
  final bool supported;
  const _NfcUnavailable({required this.supported});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.nfc_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              supported ? 'NFC deaktiviert' : 'NFC nicht verfügbar',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              supported
                  ? 'Bitte NFC in den Systemeinstellungen aktivieren.'
                  : 'Dieses Gerät unterstützt kein NFC.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
