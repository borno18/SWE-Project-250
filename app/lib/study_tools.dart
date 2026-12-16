import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'planner_data.dart';
import 'server_widgets.dart';

Future<Record?> editTask(BuildContext context, Record initial) {
  String title = initial['title'] ?? '';
  String? date = initial['date'];
  bool priority = initial['priority'] == true;
  return showDialog<Record>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, change) => AlertDialog(
        title: const Text('Study task'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: title,
              decoration: const InputDecoration(labelText: 'Task'),
              maxLines: 2,
              maxLength: 250,
              onChanged: (v) => change(() => title = v),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: priority,
              onChanged: (v) => change(() => priority = v!),
              title: const Text('High priority'),
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text(date ?? 'Due date'),
                    onPressed: () async {
                      final day = await showDatePicker(
                        context: ctx,
                        firstDate: DateTime(1),
                        lastDate: DateTime(9999, 12, 31),
                        initialDate:
                            DateTime.tryParse(date ?? '') ?? DateTime.now(),
                      );
                      if (day != null && ctx.mounted) {
                        change(() => date = dateKey(day));
                      }
                    },
                  ),
                ),
                if (date != null)
                  IconButton(
                    tooltip: 'Clear due date',
                    onPressed: () => change(() => date = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: title.trim().isEmpty || title.characters.length > 250
                ? null
                : () => Navigator.pop(ctx, <String, dynamic>{
                    'title': title.trim(),
                    'date': date,
                    'priority': priority,
                    'done': initial['done'] == true,
                  }),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

class TaskList extends StatefulWidget {
  const TaskList({super.key, required this.plan, required this.save});
  final PlannerData plan;
  final VoidCallback save;
  @override
  State<TaskList> createState() => _TaskListState();
}

class _TaskListState extends State<TaskList> {
  String view = 'Open';
  bool priorityFirst = false;
  List<Record> get tasks => widget.plan.tasks;

  Future<void> edit([Record? task]) async {
    final result = await editTask(context, task ?? {});
    if (result == null || !mounted) return;
    if (task == null) {
      tasks.add(result);
      view = 'Open';
    } else {
      task.addAll(result);
    }
    widget.save();
  }

  void remove(List<Record> deleted) {
    tasks.removeWhere(deleted.contains);
    widget.save();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed ${deleted.length} task(s).'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              tasks.addAll(deleted);
              widget.save();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final today = dateKey(DateTime.now());
    final done = tasks.where((t) => t['done'] == true).toList();
    bool late(Record t) =>
        t['done'] != true &&
        t['date'] != null &&
        (t['date'] as String).compareTo(today) < 0;
    final list =
        tasks
            .where(
              (t) => switch (view) {
                'Today' => t['date'] == today && !t['done'],
                'Overdue' => late(t),
                'Done' => t['done'] == true,
                _ => t['done'] != true,
              },
            )
            .toList()
          ..sort((a, b) {
            if (priorityFirst && a['priority'] != b['priority']) {
              return a['priority'] ? -1 : 1;
            }
            return (a['date'] as String? ?? 'z').compareTo(b['date'] ?? 'z');
          });
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card.filled(
          color: colors.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${done.length} of ${tasks.length} complete',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: tasks.isEmpty ? 0 : done.length / tasks.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: () => edit(),
          icon: const Icon(Icons.add),
          label: const Text('New task'),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final v in ['Open', 'Today', 'Overdue', 'Done'])
              ChoiceChip(
                label: Text(v),
                selected: view == v,
                onSelected: (_) => setState(() => view = v),
              ),
          ],
        ),
        SwitchListTile(
          title: const Text('High priority first'),
          value: priorityFirst,
          onChanged: (v) => setState(() => priorityFirst = v),
        ),
        if (list.isEmpty) const ListTile(title: Text('No tasks here.')),
        for (final t in list)
          Card(
            child: ListTile(
              leading: Checkbox(
                value: t['done'],
                onChanged: (v) {
                  t['done'] = v;
                  widget.save();
                },
              ),
              title: Text(
                t['title'],
                style: TextStyle(
                  decoration: t['done'] ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                [
                  if (t['priority']) 'High priority',
                  if (late(t)) 'Overdue',
                  t['date'] ?? 'No deadline',
                ].join(' · '),
                style: TextStyle(color: late(t) ? colors.error : null),
              ),
              onTap: () => edit(t),
              trailing: IconButton(
                tooltip: 'Delete task',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => remove([t]),
              ),
            ),
          ),
        if (view == 'Done' && done.isNotEmpty)
          TextButton(
            onPressed: () => remove(done),
            child: const Text('Clear completed'),
          ),
      ],
    );
  }
}

class FocusTimer extends StatefulWidget {
  const FocusTimer({super.key, required this.plan, required this.save});
  final PlannerData plan;
  final VoidCallback save;
  @override
  State<FocusTimer> createState() => _FocusTimerState();
}

class _FocusTimerState extends State<FocusTimer> {
  int length = 25;
  final watch = Stopwatch();
  Timer? timer;
  int get seconds =>
      (length * 60 - watch.elapsed.inSeconds).clamp(0, length * 60);
  void reset() {
    timer?.cancel();
    watch
      ..stop()
      ..reset();
  }

  @override
  void dispose() {
    reset();
    super.dispose();
  }

  void toggle() {
    if (watch.isRunning) {
      watch.stop();
      timer?.cancel();
    } else {
      watch.start();
      timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (seconds == 0) {
          final end = DateTime.now().subtract(
            watch.elapsed - Duration(minutes: length),
          );
          reset();
          if (length != 5) {
            widget.plan.minutes.update(
              dateKey(end),
              (m) => m + length,
              ifAbsent: () => length,
            );
            widget.save();
          }
          showMessage(
            context,
            length == 5 ? 'Break finished.' : 'Focus session saved.',
          );
        }
        setState(() {});
      });
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final now = DateTime.now();
    final total = plan.minutes[dateKey(now)] ?? 0;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Wrap(
            spacing: 6,
            children: [
              for (final m in [15, 25, 50, 5])
                ChoiceChip(
                  selected: m == length,
                  label: Text(m == 5 ? 'Break · 5' : '$m min'),
                  onSelected: watch.elapsed != Duration.zero || watch.isRunning
                      ? null
                      : (_) => setState(() => length = m),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Center(
            child: SizedBox.square(
              dimension: 210,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      value: seconds / (length * 60),
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      backgroundColor: colors.surfaceContainerHighest,
                    ),
                  ),
                  Text(
                    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}',
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: toggle,
                icon: Icon(watch.isRunning ? Icons.pause : Icons.play_arrow),
                label: Text(watch.isRunning ? 'Pause' : 'Start'),
              ),
            ),
            IconButton(
              tooltip: 'Reset timer',
              onPressed: () => setState(reset),
              icon: const Icon(Icons.restart_alt),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Keep the planner open. Only completed focus sessions count toward your goal.',
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Today · $total min'),
          trailing: DropdownButton<int>(
            value: plan.goal,
            onChanged: (v) {
              plan.goal = v!;
              widget.save();
            },
            items: [
              for (final g in [15, 30, 60, 90, 120])
                DropdownMenuItem(value: g, child: Text('Goal · $g min')),
            ],
          ),
        ),
        LinearProgressIndicator(value: (total / plan.goal).clamp(0, 1)),
        const SizedBox(height: 24),
        Text('Last seven days', style: Theme.of(context).textTheme.titleLarge),
        for (int i = 0; i < 7; i++)
          dayBar(DateTime(now.year, now.month, now.day - i)),
      ],
    );
  }

  Widget dayBar(DateTime day) {
    final m = widget.plan.minutes[dateKey(day)] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(MaterialLocalizations.of(context).formatShortDate(day)),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: (m / widget.plan.goal).clamp(0, 1),
              minHeight: 8,
            ),
          ),
          SizedBox(width: 72, child: Text('$m min', textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
