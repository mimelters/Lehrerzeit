import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_icons.dart';
import '../../core/nfc_service.dart';
import '../../data/database.dart';
import '../../viewmodels/timer_viewmodel.dart';
import '../../viewmodels/category_viewmodel.dart';
import '../tasks/task_editor_sheet.dart';
import '../tasks/task_progress_row.dart';
import 'category_picker_sheet.dart';
import 'task_picker_sheet.dart';

class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  bool _nfcSessionActive = false;

  @override
  void initState() {
    super.initState();
    _maybeStartNfcSession();
  }

  Future<void> _maybeStartNfcSession() async {
    final avail = await ref.read(nfcAvailableProvider.future);
    if (!avail || !mounted) return;
    try {
      await ref.read(nfcServiceProvider).startTimerSession();
      if (mounted) setState(() => _nfcSessionActive = true);
    } catch (_) {
      // NFC not available on this device/session, silently ignore
    }
  }

  @override
  void dispose() {
    if (_nfcSessionActive) {
      ref.read(nfcServiceProvider).stopTimerSession();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timer = ref.watch(timerProvider);
    final categoriesAsync = ref.watch(categoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Time Tracking')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TimerCard(timer: timer),
              const SizedBox(height: 32),
              _ActionButton(timer: timer),
              const SizedBox(height: 40),
              Text(
                'Kategorie wählen',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              categoriesAsync.when(
                data: (cats) => _CategoryGrid(
                  categories: cats,
                  activeId: timer.runningEntry?.categoryId,
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Fehler: $e'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  final TimerState timer;
  const _TimerCard({required this.timer});

  String _format(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cat = timer.runningCategory;
    final color =
        cat != null ? Color(cat.colorValue) : scheme.surfaceContainerHighest;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Column(
        children: [
          if (cat != null) ...[
            Icon(categoryIconData(cat.iconName), color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              cat.name,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Keine aktive Tätigkeit',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          Text(
            _format(timer.elapsed),
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontFeatures: [const FontFeature.tabularFigures()],
                  color: timer.isRunning ? color : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w300,
                ),
          ),
          if (timer.isRunning && timer.runningEntry != null) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _StartTimeChip(
                  startTime: timer.runningEntry!.startTime,
                  color: color,
                ),
                if (cat != null)
                  _TaskChip(
                      category: cat, task: timer.runningTask, color: color),
              ],
            ),
            if (timer.runningTask?.totalCount != null)
              TaskProgressRow(task: timer.runningTask!, color: color),
          ],
        ],
      ),
    );
  }
}

class _TaskChip extends ConsumerWidget {
  final Category category;
  final Task? task;
  final Color color;
  const _TaskChip({
    required this.category,
    required this.task,
    required this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ActionChip(
      avatar: Icon(task == null ? Icons.add_task : Icons.task_alt,
          size: 14, color: color),
      label: Text(task?.name ?? 'Aufgabe wählen',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 12)),
      backgroundColor: color.withValues(alpha: 0.08),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
      visualDensity: VisualDensity.compact,
      onPressed: () => _pickTask(context, ref),
    );
  }

  Future<void> _pickTask(BuildContext context, WidgetRef ref) async {
    // Read up front: this chip disappears if the timer is stopped meanwhile.
    final timer = ref.read(timerProvider.notifier);
    final pick = await showModalBottomSheet<TaskPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          TaskPickerSheet(category: category, selectedId: task?.id),
    );
    if (pick == null) return;
    if (!pick.create) {
      await timer.assignTask(pick.task);
      return;
    }
    if (!context.mounted) return;
    final created = await showModalBottomSheet<Task>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TaskEditorSheet(
        categories: [category],
        initialCategoryId: category.id,
      ),
    );
    if (created != null) await timer.assignTask(created);
  }
}

class _StartTimeChip extends ConsumerWidget {
  final DateTime startTime;
  final Color color;
  const _StartTimeChip({required this.startTime, required this.color});

  String _fmt(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ActionChip(
      avatar: Icon(Icons.edit_outlined, size: 14, color: color),
      label: Text('Start: ${_fmt(startTime)}',
          style: TextStyle(color: color, fontSize: 12)),
      backgroundColor: color.withValues(alpha: 0.08),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
      visualDensity: VisualDensity.compact,
      onPressed: () => _pickStartTime(context, ref),
    );
  }

  Future<void> _pickStartTime(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(startTime),
      helpText: 'Startzeit ändern',
    );
    if (picked == null || !context.mounted) return;

    var newStart = DateTime(
      now.year, now.month, now.day, picked.hour, picked.minute,
    );
    if (newStart.isAfter(now)) {
      newStart = newStart.subtract(const Duration(days: 1));
    }
    final error =
        await ref.read(timerProvider.notifier).updateStartTime(newStart);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }
}

class _ActionButton extends ConsumerWidget {
  final TimerState timer;
  const _ActionButton({required this.timer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (timer.isRunning) {
      return FilledButton.icon(
        onPressed: () => ref.read(timerProvider.notifier).stop(),
        icon: const Icon(Icons.stop_rounded),
        label: const Text('Stopp'),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.red.shade700,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
      );
    }
    return FilledButton.icon(
      onPressed: () => _pickAndStart(context, ref),
      icon: const Icon(Icons.play_arrow_rounded),
      label: const Text('Starten'),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }

  Future<void> _pickAndStart(BuildContext context, WidgetRef ref) async {
    final cats = ref.read(categoryProvider).value ?? [];
    if (cats.isEmpty) return;
    final picked = await showModalBottomSheet<Category>(
      context: context,
      builder: (_) => CategoryPickerSheet(categories: cats),
    );
    if (picked != null && context.mounted) {
      ref.read(timerProvider.notifier).start(picked);
    }
  }
}

class _CategoryGrid extends ConsumerWidget {
  final List<Category> categories;
  final int? activeId;
  const _CategoryGrid({required this.categories, this.activeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: categories.map((cat) {
        final color = Color(cat.colorValue);
        final isActive = cat.id == activeId;
        return ActionChip(
          avatar: Icon(categoryIconData(cat.iconName),
              size: 16, color: isActive ? Colors.white : color),
          label: Text(cat.name),
          backgroundColor:
              isActive ? color : color.withValues(alpha: 0.1),
          labelStyle: TextStyle(
            color: isActive ? Colors.white : color,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            fontSize: 12,
          ),
          side: BorderSide(color: color.withValues(alpha: 0.4)),
          onPressed: () {
            if (isActive) {
              ref.read(timerProvider.notifier).stop();
            } else {
              ref.read(timerProvider.notifier).start(cat);
            }
          },
        );
      }).toList(),
    );
  }
}
