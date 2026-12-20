import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../viewmodels/task_viewmodel.dart';

/// Creates or edits a task. Pops with the saved [Task], or null if cancelled.
class TaskEditorSheet extends ConsumerStatefulWidget {
  final List<Category> categories;
  final Task? existing;

  /// Preselected category for a new task.
  final int? initialCategoryId;

  /// Whether the category may be changed. Must be false once time is booked,
  /// so that a task and its bookings always share the same category.
  final bool canChangeCategory;

  const TaskEditorSheet({
    super.key,
    required this.categories,
    this.existing,
    this.initialCategoryId,
    this.canChangeCategory = true,
  });

  @override
  ConsumerState<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends ConsumerState<TaskEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _totalCtrl;
  late int _categoryId;
  DateTime? _dueDate;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _totalCtrl = TextEditingController(text: e?.totalCount?.toString() ?? '');
    _categoryId = e?.categoryId ??
        widget.initialCategoryId ??
        widget.categories.first.id;
    _dueDate = e?.dueDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _totalCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final controller = ref.read(taskControllerProvider);
    final name = _nameCtrl.text.trim();
    final parsed = int.tryParse(_totalCtrl.text);
    final total = parsed == null || parsed == 0 ? null : parsed;
    final Task task;
    if (_isEdit) {
      task = await controller.edit(
        original: widget.existing!,
        name: name,
        categoryId: _categoryId,
        dueDate: _dueDate,
        totalCount: total,
      );
    } else {
      task = await controller.add(
        name: name,
        categoryId: _categoryId,
        dueDate: _dueDate,
        totalCount: total,
      );
    }
    if (mounted) Navigator.pop(context, task);
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: 'Fällig am',
    );
    if (picked != null && mounted) setState(() => _dueDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final valid = _nameCtrl.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 24, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isEdit ? 'Aufgabe bearbeiten' : 'Neue Aufgabe',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameCtrl,
              autofocus: !_isEdit,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'z. B. LK1 Klausur 1',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _categoryId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Kategorie',
                border: const OutlineInputBorder(),
                helperText: widget.canChangeCategory
                    ? null
                    : 'Nicht änderbar, da bereits Zeit gebucht ist.',
              ),
              items: widget.categories
                  .map((c) => DropdownMenuItem(
                        value: c.id,
                        child: Row(
                          children: [
                            Icon(categoryIconData(c.iconName),
                                size: 18, color: Color(c.colorValue)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(c.name,
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: widget.canChangeCategory
                  ? (v) => setState(() => _categoryId = v!)
                  : null,
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.event, size: 20),
              title: const Text('Fällig am (optional)'),
              subtitle: Text(
                  _dueDate == null ? 'Kein Datum' : formatDate(_dueDate!)),
              trailing: _dueDate == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: 'Datum entfernen',
                      onPressed: () => setState(() => _dueDate = null),
                    ),
              onTap: _pickDueDate,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _totalCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(
                labelText: 'Anzahl (optional)',
                helperText: 'z. B. 28 Klausuren, um den Fortschritt zu zählen',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: valid && !_saving ? _save : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_isEdit ? 'Speichern' : 'Hinzufügen'),
            ),
          ],
        ),
      ),
    );
  }
}
