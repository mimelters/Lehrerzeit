import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../viewmodels/entry_viewmodel.dart';
import '../../viewmodels/task_viewmodel.dart';

class ManualEntrySheet extends ConsumerStatefulWidget {
  final List<Category> categories;
  final TimeEntry? existing;

  const ManualEntrySheet({
    super.key,
    required this.categories,
    this.existing,
  });

  @override
  ConsumerState<ManualEntrySheet> createState() => _ManualEntrySheetState();
}

class _ManualEntrySheetState extends ConsumerState<ManualEntrySheet> {
  late int _categoryId;
  int? _taskId;
  late DateTime _date;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late TextEditingController _noteCtrl;
  String? _overlapWarning;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _categoryId = e.categoryId;
      _taskId = e.taskId;
      _date = dayKey(e.startTime);
      _start = TimeOfDay.fromDateTime(e.startTime);
      _end = TimeOfDay.fromDateTime(e.endTime ?? e.startTime);
      _noteCtrl = TextEditingController(text: e.note ?? '');
    } else {
      final now = DateTime.now();
      _categoryId = widget.categories.first.id;
      _date = dayKey(now);
      _start = TimeOfDay(hour: now.hour, minute: 0);
      _end = TimeOfDay(hour: now.hour + 1, minute: 0);
      _noteCtrl = TextEditingController();
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  DateTime get _startDt => DateTime(
      _date.year, _date.month, _date.day, _start.hour, _start.minute);
  DateTime get _endDt =>
      DateTime(_date.year, _date.month, _date.day, _end.hour, _end.minute);

  bool get _validRange => _endDt.isAfter(_startDt);

  Future<void> _checkOverlap() async {
    if (!_validRange) {
      setState(() => _overlapWarning = null);
      return;
    }
    final hits = await ref.read(manualEntryProvider).overlaps(
          _startDt,
          _endDt,
          excludeId: widget.existing?.id,
        );
    setState(() {
      _overlapWarning = hits.isEmpty
          ? null
          : 'Überschneidet sich mit ${hits.length} '
              '${hits.length == 1 ? 'Buchung' : 'Buchungen'}.';
    });
  }

  Future<void> _save() async {
    final controller = ref.read(manualEntryProvider);
    final note = _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim();
    if (_isEdit) {
      await controller.edit(
        original: widget.existing!,
        categoryId: _categoryId,
        taskId: _taskId,
        start: _startDt,
        end: _endDt,
        note: note,
      );
    } else {
      await controller.add(
        categoryId: _categoryId,
        taskId: _taskId,
        start: _startDt,
        end: _endDt,
        note: note,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _isEdit ? 'Eintrag bearbeiten' : 'Zeit nachtragen',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              initialValue: _categoryId,
              decoration: const InputDecoration(
                labelText: 'Kategorie',
                border: OutlineInputBorder(),
              ),
              items: widget.categories
                  .map((c) => DropdownMenuItem(
                        value: c.id,
                        child: Row(
                          children: [
                            Icon(categoryIconData(c.iconName),
                                size: 18, color: Color(c.colorValue)),
                            const SizedBox(width: 8),
                            Text(c.name),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (v) => setState(() {
                if (v != _categoryId) _taskId = null;
                _categoryId = v!;
              }),
            ),
            ..._taskField(),
            const SizedBox(height: 16),
            _PickerTile(
              icon: Icons.calendar_today,
              label: 'Datum',
              value: formatDate(_date),
              onTap: _pickDate,
            ),
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule,
                    label: 'Beginn',
                    value: _start.format(context),
                    onTap: () => _pickTime(isStart: true),
                  ),
                ),
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule,
                    label: 'Ende',
                    value: _end.format(context),
                    onTap: () => _pickTime(isStart: false),
                  ),
                ),
              ],
            ),
            if (!_validRange)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Das Ende muss nach dem Beginn liegen.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
            if (_overlapWarning != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber,
                        size: 16, color: Colors.orange.shade800),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _overlapWarning!,
                        style: TextStyle(
                            color: Colors.orange.shade800, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Notiz (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _validRange ? _save : null,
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

  /// Task dropdown; hidden when the category has no tasks to choose from.
  List<Widget> _taskField() {
    final all = ref.watch(tasksProvider).value ?? [];
    final choices = openTasks(all, categoryId: _categoryId);
    // An already assigned task stays selectable after it was completed.
    if (!choices.any((t) => t.task.id == _taskId)) {
      choices.addAll(all.where((t) => t.task.id == _taskId));
    }
    if (choices.isEmpty) return const [];
    return [
      const SizedBox(height: 16),
      DropdownButtonFormField<int?>(
        key: ValueKey('task-$_categoryId'),
        initialValue: _taskId,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Aufgabe (optional)',
          border: OutlineInputBorder(),
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('Ohne Aufgabe')),
          for (final t in choices)
            DropdownMenuItem(
              value: t.task.id,
              child: Text(t.task.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => _taskId = v),
      ),
    ];
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _date = picked);
      _checkOverlap();
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _start = picked;
        } else {
          _end = picked;
        }
      });
      _checkOverlap();
    }
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, size: 20),
      title: Text(label, style: Theme.of(context).textTheme.labelMedium),
      subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge),
      onTap: onTap,
    );
  }
}
