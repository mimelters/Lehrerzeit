import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/models/absence_days.dart';
import '../../viewmodels/absence_viewmodel.dart';

class AbsenceEntrySheet extends ConsumerStatefulWidget {
  const AbsenceEntrySheet({super.key});

  @override
  ConsumerState<AbsenceEntrySheet> createState() => _AbsenceEntrySheetState();
}

class _AbsenceEntrySheetState extends ConsumerState<AbsenceEntrySheet> {
  DateTime _date = DateTime.now();
  AbsenceType _type = AbsenceType.sick;
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final note = _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim();
    await ref
        .read(absenceProvider.notifier)
        .add(date: _date, type: _type, note: note);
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
            Text('Abwesenheit eintragen',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today, size: 20),
              title: const Text('Datum'),
              subtitle: Text(formatDate(_date)),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            SegmentedButton<AbsenceType>(
              segments: const [
                ButtonSegment(
                  value: AbsenceType.sick,
                  icon: Icon(Icons.sick_outlined),
                  label: Text('Krank'),
                ),
                ButtonSegment(
                  value: AbsenceType.vacation,
                  icon: Icon(Icons.beach_access_outlined),
                  label: Text('Urlaub'),
                ),
                ButtonSegment(
                  value: AbsenceType.other,
                  icon: Icon(Icons.event_outlined),
                  label: Text('Sonstiges'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Notiz (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Hinzufügen'),
            ),
          ],
        ),
      ),
    );
  }
}
