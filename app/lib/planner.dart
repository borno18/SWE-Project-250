import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'planner_data.dart';
import 'study_tools.dart';
import 'server_widgets.dart';
import 'update_tile.dart';

class Planner extends StatefulWidget {
  const Planner({super.key, required this.data});
  final Record data;
  @override
  State<Planner> createState() => _PlannerState();
}

class _PlannerState extends State<Planner> {
  late final plan = PlannerData(widget.data['profile']['registration']);
  late final rows = records(widget.data, 'updates');
  final search = TextEditingController();
  int tab = 0;
  String? course, kind;
  String filter = 'All';
  DateTime? selected;
  bool ready = false, failed = false;
  late final Timer clock;

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
    plan.load().then(
      (_) {
        if (mounted) setState(() => ready = true);
      },
      onError: (Object _) {
        if (mounted) setState(() => failed = true);
      },
    );
  }

  @override
  void dispose() {
    clock.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {});
    try {
      await plan.save();
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not save changes on this device.');
      }
    }
  }

  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showMessage(context, 'Copied to clipboard.');
  }

  void reset() {
    course = kind = null;
    filter = 'All';
    search.clear();
    selected = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study planner'),
        actions: [
          IconButton(
            tooltip: 'About your planner',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('On this device'),
                content: const Text(
                  'Tasks, study time, bookmarks and notes stay on this device for your account after logout. Your CR cannot see them. Reopen the planner after refreshing the dashboard for new updates. Times use your device clock.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: failed
              ? const Text('Could not load your planner. Reopen it to retry.')
              : !ready
              ? const CircularProgressIndicator()
              : IndexedStack(
                  index: tab,
                  children: [
                    feed(false),
                    feed(true),
                    TaskList(plan: plan, save: save),
                    FocusTimer(plan: plan, save: save),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() {
          tab = i;
          reset();
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Agenda',
          ),
          NavigationDestination(
            icon: Icon(Icons.collections_bookmark_outlined),
            label: 'Library',
          ),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            label: 'Focus',
          ),
        ],
      ),
    );
  }

  Widget feed(bool library) {
    if (tab != (library ? 1 : 0)) return const SizedBox.shrink();
    final now = DateTime.now();
    final all = library
        ? rows.reversed.toList()
        : agenda(
            rows,
            widget.data['semester'],
            selected ?? now,
            selected == null ? 7 : 1,
          );
    final hints = library ? <String, String>{} : scheduleHints(all);
    final codes =
        rows.map((r) => r['code']).whereType<String>().toSet().toList()..sort();
    final options = library
        ? [
            'All',
            'Saved',
            'With notes',
            'Unread notices',
            'Open assignments',
            'Overdue',
            'Completed',
            'Teacher links',
            'Student notes',
          ]
        : ['All', 'Upcoming', 'Conflicts', 'Deadlines'];
    String? hint(Record r) => hints["${rowKey(r)}@${r['date']}"];
    final visible = all.where((r) {
      final id = rowKey(r);
      if (!matchesQuery(r, search.text) ||
          course != null && course != r['code'] ||
          kind != null && kind != r['kind']) {
        return false;
      }
      final open = r['kind'] == 'assignment' && !plan.done.contains(id);
      return switch (filter) {
        'Saved' => plan.saved.contains(id),
        'With notes' => plan.notes.containsKey(id),
        'Unread notices' => r['kind'] == 'notice' && !plan.read.contains(id),
        'Open assignments' => open,
        'Overdue' => open && startOf(r)?.isBefore(now) == true,
        'Completed' => plan.done.contains(id),
        'Teacher links' => r['category'] == 'teacher',
        'Student notes' => r['category'] == 'notes',
        'Upcoming' => !startOf(r)!.isBefore(now),
        'Conflicts' => hint(r) == 'Time conflict',
        'Deadlines' => open || r['kind'] == 'exam',
        _ => true,
      };
    }).toList();
    final dates = visible.map((r) => r['date']).toSet();
    final colors = Theme.of(context).colorScheme;
    return ListView.builder(
      key: ValueKey(library),
      padding: const EdgeInsets.all(16),
      itemCount: visible.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card.filled(
                color: colors.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        library
                            ? 'Course library'
                            : selected == null
                            ? 'Next seven days'
                            : MaterialLocalizations.of(
                                context,
                              ).formatFullDate(selected!),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        library
                            ? '${visible.length} results · ${rows.where((r) => plan.saved.contains(rowKey(r))).length} saved'
                            : '${visible.length} events · ${dates.length} active days',
                        style: TextStyle(color: colors.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
              ),
              SearchBar(
                controller: search,
                hintText: 'Search titles, courses, rooms',
                leading: const Icon(Icons.search),
                elevation: const WidgetStatePropertyAll(0),
                onChanged: (_) => setState(() {}),
                trailing: [
                  IconButton(
                    tooltip: 'Reset filters',
                    icon: const Icon(Icons.filter_alt_off_outlined),
                    onPressed: () => setState(reset),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (!library)
                    ActionChip(
                      avatar: const Icon(Icons.date_range),
                      label: Text(selected == null ? 'Pick day' : 'Change day'),
                      onPressed: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: selected ?? now,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100, 12, 31),
                        );
                        if (date != null && mounted) {
                          setState(() => selected = date);
                        }
                      },
                    ),
                  menuChip(course ?? 'Course', [
                    'All courses',
                    ...codes,
                  ], (v) => course = v == 'All courses' ? null : v),
                  menuChip(
                    updateKinds[kind] ?? 'Type',
                    ['All types', ...updateKinds.values],
                    (v) => kind = v == 'All types'
                        ? null
                        : updateKinds.keys.firstWhere(
                            (k) => updateKinds[k] == v,
                          ),
                  ),
                  menuChip(filter, options, (v) => filter = v),
                  if (visible.isNotEmpty)
                    IconButton(
                      tooltip: 'Copy results',
                      onPressed: () => copy(visible.map(summary).join('\n')),
                      icon: const Icon(Icons.copy_all_outlined),
                    ),
                ],
              ),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text('No matching updates.'),
                      TextButton(
                        onPressed: () => setState(reset),
                        child: const Text('Clear filters'),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }
        final r = visible[i - 1];
        final start = startOf(r);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!library && (i == 1 || visible[i - 2]['date'] != r['date']))
              SectionHeading(
                MaterialLocalizations.of(context).formatFullDate(start!),
              ),
            if (library && r['kind'] == 'resource')
              SectionHeading(
                '${r['code']} · ${resourceSections[r['category']]}',
              ),
            if (hint(r) != null)
              Text(
                hint(r)!,
                style: TextStyle(
                  color: hint(r) == 'Time conflict'
                      ? colors.error
                      : colors.primary,
                ),
              ),
            UpdateTile(update: r, showCourse: true, trailing: actions(r)),
            if (plan.notes.containsKey(rowKey(r)))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SelectableText(plan.notes[rowKey(r)]!),
              ),
          ],
        );
      },
    );
  }

  Widget menuChip(
    String label,
    List<String> values,
    ValueChanged<String> choose,
  ) {
    return PopupMenuButton<String>(
      onSelected: (v) => setState(() => choose(v)),
      itemBuilder: (_) => [
        for (final v in values) PopupMenuItem(value: v, child: Text(v)),
      ],
      child: Chip(
        label: Text(label),
        avatar: const Icon(Icons.expand_more, size: 18),
      ),
    );
  }

  Widget actions(Record row) {
    final id = rowKey(row);
    final saved = plan.saved.contains(id);
    final assignment = row['kind'] == 'assignment';
    final notice = row['kind'] == 'notice';
    final status = assignment ? plan.done : plan.read;
    final checked = status.contains(id);
    final start = startOf(row);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (start != null)
          Flexible(
            child: Text(
              checked && assignment
                  ? 'Done'
                  : relativeTime(start, DateTime.now()),
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        if (checked && notice) const Icon(Icons.done_all, size: 18),
        IconButton(
          tooltip: saved ? 'Remove bookmark' : 'Bookmark',
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
          onPressed: () {
            if (!plan.saved.add(id)) plan.saved.remove(id);
            save();
          },
        ),
        PopupMenuButton<String>(
          tooltip: 'Update actions',
          onSelected: (value) async {
            switch (value) {
              case 'copy':
                await copy(row['url'] ?? summary(row));
                return;
              case 'check':
                if (!status.add(id)) status.remove(id);
              case 'note':
                String note = plan.notes[id] ?? '';
                final result = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Private note'),
                    scrollable: true,
                    content: TextFormField(
                      initialValue: note,
                      maxLength: 500,
                      maxLines: 4,
                      onChanged: (v) => note = v,
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, note.trim()),
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                );
                if (result == null || !mounted) return;
                if (result.isEmpty) {
                  plan.notes.remove(id);
                } else {
                  plan.notes[id] = result;
                }
              case 'task':
                final task = await editTask(context, {
                  'title': "${row['code']} · ${row['title']}",
                  'date': row['date'],
                });
                if (task == null || !mounted) return;
                plan.tasks.add(task);
                showMessage(context, 'Added to Tasks.');
            }
            await save();
          },
          itemBuilder: (_) => [
            if (assignment || notice)
              PopupMenuItem(
                value: 'check',
                child: Text(
                  assignment
                      ? (checked ? 'Reopen assignment' : 'Mark done')
                      : (checked ? 'Mark unread' : 'Mark read'),
                ),
              ),
            const PopupMenuItem(value: 'task', child: Text('Create task')),
            const PopupMenuItem(value: 'note', child: Text('Private note')),
            PopupMenuItem(
              value: 'copy',
              child: Text(row['url'] == null ? 'Copy details' : 'Copy link'),
            ),
          ],
        ),
      ],
    );
  }
}
