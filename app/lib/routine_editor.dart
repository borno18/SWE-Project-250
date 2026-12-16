import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'server_widgets.dart';

class RoutineEditor extends StatelessWidget {
  const RoutineEditor({super.key, required this.account});

  final Account account;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit class routine')),
      body: ServerView(
        load: () => account.get('/cr/routine'),
        builder: (data, _) => RoutineDraft(account: account, data: data),
      ),
    );
  }
}

class RoutineDraft extends StatefulWidget {
  const RoutineDraft({super.key, required this.account, required this.data});

  final Account account;
  final Record data;

  @override
  State<RoutineDraft> createState() => _RoutineDraftState();
}

class _RoutineDraftState extends State<RoutineDraft> {
  late final courses = {
    for (final row in records(widget.data, 'courses')) row['id'] as int: row,
  };
  late final slots = [...records(widget.data, 'slots')];
  int day = 0;
  bool saving = false;
  String? error;

  final undo = <List<Record>>[];
  final redo = <List<Record>>[];
  void snapshot() {
    undo.add([...slots]);
    if (undo.length > 50) undo.removeAt(0);
    redo.clear();
  }

  void restore(List<List<Record>> from, List<List<Record>> to) {
    setState(() {
      to.add([...slots]);
      slots
        ..clear()
        ..addAll(from.removeLast());
      error = null;
    });
  }

  Future<void> edit([Record? slot, bool duplicate = false]) async {
    final result = await showDialog<Record>(
      context: context,
      builder: (_) => RoutineSlotForm(
        courses: courses,
        slot: duplicate ? ({...slot!}..remove('id')) : slot ?? {'weekday': day},
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      snapshot();
      if (slot == null || duplicate) {
        slots.add(result);
      } else {
        slots[slots.indexOf(slot)] = result;
      }
      day = result['weekday'] as int;
      error = null;
    });
  }

  Future<void> importDraft() async {
    final imported = await showDialog<List<Record>>(
      context: context,
      builder: (_) => RoutineImport(courses: courses),
    );
    if (imported == null || !mounted) return;
    setState(() {
      snapshot();
      slots
        ..clear()
        ..addAll(imported);
      day = slots.first['weekday'] as int;
      error = null;
    });
    await preview();
  }

  String? scheduleError() {
    if (slots.length > 60) return 'A routine can have up to 60 weekly classes.';
    final ordered = [...slots]..sort(compareSlots);
    int? previousDay;
    var previousEnd = 0;
    for (final row in ordered) {
      final weekday = row['weekday'] as int;
      final start = minutesOf(row['time']);
      final end = minutesOf(row['end_time']);
      final course = courses[row['course_id']]?['code'];
      if (start == null || end == null || end <= start) {
        return 'Set a valid start and end time for $course on ${weekdays[weekday]}.';
      }
      if (weekday == previousDay && start < previousEnd) {
        return '${weekdays[weekday]} has overlapping classes at ${row['time']}.';
      }
      previousDay = weekday;
      previousEnd = end;
    }
    return null;
  }

  bool validateSchedule() {
    final problem = scheduleError();
    if (problem == null) return true;
    setState(() => error = problem);
    return false;
  }

  Future<void> preview() async {
    if (!validateSchedule()) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Weekly timetable'),
        content: SizedBox(
          width: 900,
          child: RoutineGrid(slots: slots, courses: courses),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> publish() async {
    if (!validateSchedule()) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Publish class routine?'),
        content: Text(
          slots.isEmpty
              ? 'This will clear the current weekly routine.'
              : 'Replace the current weekly routine with these ${slots.length} classes?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.account.post('/cr/routine', {
        'version': widget.data['version'],
        'slots': slots,
      });
      if (!mounted) return;
      showMessage(context, 'Class routine published.');
      Navigator.pop(context);
    } on ApiError catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final daySlots = slots.where((row) => row['weekday'] == day).toList()
      ..sort(compareSlots);
    return PopScope(
      canPop: !saving,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SummaryCard(
            icon: Icons.calendar_month_outlined,
            title: widget.data['semester'] as String,
            subtitle: 'Draft · ${slots.length} weekly classes',
          ),
          if (courses.isEmpty)
            const ListTile(title: Text('No courses in the current semester.'))
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var index = 0; index < weekdays.length; index++)
                  ChoiceChip(
                    label: Text(weekdays[index].substring(0, 3)),
                    selected: day == index,
                    onSelected: saving
                        ? null
                        : (_) => setState(() => day = index),
                  ),
              ],
            ),
            Row(
              children: [
                Expanded(child: SectionHeading(weekdays[day])),
                IconButton(
                  tooltip: 'Undo edit',
                  onPressed: saving || undo.isEmpty
                      ? null
                      : () => restore(undo, redo),
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Redo edit',
                  onPressed: saving || redo.isEmpty
                      ? null
                      : () => restore(redo, undo),
                  icon: const Icon(Icons.redo),
                ),
                IconButton(
                  tooltip: 'Copy spreadsheet',
                  onPressed: saving || slots.isEmpty
                      ? null
                      : () async {
                          if (!validateSchedule()) return;
                          await Clipboard.setData(
                            ClipboardData(text: routineSheet(slots, courses)),
                          );
                          if (context.mounted) {
                            showMessage(
                              context,
                              'Timetable copied for spreadsheet paste.',
                            );
                          }
                        },
                  icon: const Icon(Icons.copy_all_outlined),
                ),
              ],
            ),
            if (daySlots.isEmpty)
              const ListTile(title: Text('No weekly classes on this day.')),
            for (final row in daySlots)
              ListTile(
                title: Text(
                  '${courses[row['course_id']]?['code']} · ${courses[row['course_id']]?['name']}',
                ),
                subtitle: Text(slotDetails(row)),
                onTap: saving ? null : () => edit(row),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Duplicate class',
                      onPressed: saving || slots.length >= 60
                          ? null
                          : () => edit(row, true),
                      icon: const Icon(Icons.copy_outlined),
                    ),
                    IconButton(
                      tooltip: 'Remove from draft',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: saving
                          ? null
                          : () => setState(() {
                              snapshot();
                              slots.remove(row);
                              error = null;
                            }),
                    ),
                  ],
                ),
              ),
            OutlinedButton.icon(
              onPressed: saving || slots.length >= 60 ? null : () => edit(),
              icon: const Icon(Icons.add),
              label: const Text('Add weekly class'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: saving ? null : importDraft,
              icon: const Icon(Icons.content_paste),
              label: const Text('Paste from spreadsheet'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: saving ? null : preview,
              child: const Text('Preview timetable'),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: saving ? null : publish,
              child: Text(saving ? 'Publishing…' : 'Publish routine'),
            ),
          ],
        ],
      ),
    );
  }
}

class RoutineSlotForm extends StatefulWidget {
  const RoutineSlotForm({super.key, required this.courses, required this.slot});

  final Map<int, Record> courses;
  final Record slot;

  @override
  State<RoutineSlotForm> createState() => _RoutineSlotFormState();
}

class _RoutineSlotFormState extends State<RoutineSlotForm> {
  final form = GlobalKey<FormState>();
  late final values = Map<String, dynamic>.from(widget.slot);
  String? error;

  void save() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    if (minutesOf(values['end_time'])! <= minutesOf(values['time'])!) {
      setState(() => error = 'End time must be after start time.');
      return;
    }
    Navigator.pop(context, values);
  }

  Widget timeField(String label, String key) {
    return textEntry(
      label,
      (value) => values[key] = value,
      initial: widget.slot[key] as String?,
      hint: 'HH:MM (24 hour)',
      keyboard: TextInputType.datetime,
      validator: (value) =>
          minutesOf(value?.trim()) == null ? 'Enter a time like 09:00.' : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.slot['course_id'] == null
            ? 'Add weekly class'
            : 'Edit weekly class',
      ),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            dropdownEntry(
              'Day',
              weekdays.asMap(),
              initial: values['weekday'] as int,
              saved: (value) => values['weekday'] = value,
            ),
            dropdownEntry(
              'Course',
              {
                for (final entry in widget.courses.entries)
                  entry.key: '${entry.value['code']} · ${entry.value['name']}',
              },
              initial: values['course_id'] as int?,
              saved: (value) => values['course_id'] = value,
            ),
            timeField('Start time', 'time'),
            timeField('End time', 'end_time'),
            textEntry(
              'Room',
              (value) => values['room'] = value,
              initial: widget.slot['room'] as String?,
            ),
            textEntry(
              'Instructor initials (optional)',
              (value) => values['instructor'] = value,
              initial: widget.slot['instructor'] as String?,
              validator: (value) => (value?.trim().length ?? 0) > 40
                  ? 'Use up to 40 characters.'
                  : null,
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: save, child: const Text('Save to draft')),
      ],
    );
  }
}

class RoutineImport extends StatefulWidget {
  const RoutineImport({super.key, required this.courses});

  final Map<int, Record> courses;

  @override
  State<RoutineImport> createState() => _RoutineImportState();
}

class _RoutineImportState extends State<RoutineImport> {
  String cells = '';
  String? error;

  void loadDraft() {
    try {
      Navigator.pop(context, parseRoutineSheet(cells, widget.courses));
    } on FormatException catch (failure) {
      setState(() => error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Paste weekly classes'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Copy six spreadsheet columns in this order: Day, Course code, Start time, End time, Room, Instructor. Use 24-hour times, such as 09:00. Instructor can be blank.',
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(labelText: 'Spreadsheet rows'),
              maxLines: 5,
              onChanged: (value) => cells = value,
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: loadDraft,
          child: const Text('Replace draft and preview'),
        ),
      ],
    );
  }
}

String routineSheet(List<Record> slots, Map<int, Record> courses) {
  String cell(Object? value) {
    final text = (value ?? '')
        .toString()
        .replaceAll(RegExp(r'[\t\r\n]'), ' ')
        .trim();
    return RegExp(r'^[=+@-]').hasMatch(text) ? "'$text" : text;
  }

  return [
    'Day\tCourse code\tStart time\tEnd time\tRoom\tInstructor',
    for (final row in [...slots]..sort(compareSlots))
      [
        weekdays[row['weekday']],
        courses[row['course_id']]!['code'],
        row['time'],
        row['end_time'],
        row['room'],
        row['instructor'],
      ].map(cell).join('\t'),
  ].join('\n');
}

List<Record> parseRoutineSheet(String text, Map<int, Record> courses) {
  String normalizeCode(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'\s+'), '');
  final courseIds = {
    for (final entry in courses.entries)
      normalizeCode(entry.value['code'] as String): entry.key,
  };
  final result = <Record>[];
  final lines = text.split(RegExp(r'\r?\n'));
  for (var index = 0; index < lines.length; index++) {
    if (lines[index].trim().isEmpty) continue;
    final cells = lines[index].split('\t').map((cell) => cell.trim()).toList();
    if (result.isEmpty && cells.first.toLowerCase() == 'day') continue;
    final line = index + 1;
    if (cells.length != 5 && cells.length != 6) {
      throw FormatException(
        'Row $line needs Day, Course code, Start time, End time, Room, and an optional Instructor.',
      );
    }
    final [dayName, code, startTime, endTime, room, ...optional] = cells;
    final instructor = optional.isEmpty ? '' : optional.first;
    final day = weekdays.indexWhere(
      (day) => day.toLowerCase() == dayName.toLowerCase(),
    );
    final courseId = courseIds[normalizeCode(code)];
    final start = minutesOf(startTime);
    final end = minutesOf(endTime);
    if (day < 0) throw FormatException('Row $line has an unknown weekday.');
    if (courseId == null) {
      throw FormatException('Row $line has a course outside this semester.');
    }
    if (start == null || end == null || end <= start) {
      throw FormatException(
        'Row $line needs a valid start and end time in HH:MM format.',
      );
    }
    if (room.isEmpty || room.length > 120 || instructor.length > 40) {
      throw FormatException('Check the room and instructor in row $line.');
    }
    result.add({
      'weekday': day,
      'course_id': courseId,
      'time': startTime,
      'end_time': endTime,
      'room': room,
      'instructor': instructor,
    });
  }
  if (result.isEmpty || result.length > 60) {
    throw const FormatException('Paste between 1 and 60 weekly classes.');
  }
  return result;
}

int? minutesOf(Object? time) {
  if (time is! String ||
      !RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch(time)) {
    return null;
  }
  final parts = time.split(':');
  return int.parse(parts.first) * 60 + int.parse(parts.last);
}

int compareSlots(Record a, Record b) {
  final weekdayOrder = (a['weekday'] as int).compareTo(b['weekday'] as int);
  if (weekdayOrder != 0) return weekdayOrder;
  return (a['time'] as String).compareTo(b['time'] as String);
}

String slotDetails(Record row) {
  final end = row['end_time'];
  return [
    if (end == null)
      '${row['time']} · Add an end time'
    else
      '${row['time']}–$end',
    'Room ${row['room']}',
    if ((row['instructor'] as String?)?.isNotEmpty == true) row['instructor'],
  ].join(' · ');
}

class RoutineGrid extends StatelessWidget {
  const RoutineGrid({super.key, required this.slots, required this.courses});

  final List<Record> slots;
  final Map<int, Record> courses;

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) return const Text('No weekly classes to preview.');
    final colors = Theme.of(context).colorScheme;
    const hourWidth = 108.0;
    const dayWidth = 50.0;
    const rowHeight = 72.0;
    var firstHour = 8;
    var lastHour = 17;
    for (final slot in slots) {
      final startHour = minutesOf(slot['time'])! ~/ 60;
      final endHour = (minutesOf(slot['end_time'])! / 60).ceil();
      if (startHour < firstHour) firstHour = startHour;
      if (endHour > lastHour) lastHour = endHour;
    }

    Widget classBlock(Record slot) {
      final code = courses[slot['course_id']]?['code'];
      final start = minutesOf(slot['time'])!;
      final end = minutesOf(slot['end_time'])!;
      return Positioned(
        left: (start / 60 - firstHour) * hourWidth,
        width: (end - start) * hourWidth / 60,
        top: 3,
        bottom: 3,
        child: Tooltip(
          message: '$code · ${slotDetails(slot)}',
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.surface),
            ),
            child: Text(
              '$code\n${slot['instructor'] ?? ''} · ${slot['room']}',
              overflow: TextOverflow.ellipsis,
              maxLines: 3,
              style: TextStyle(
                color: colors.onSecondaryContainer,
                fontSize: 12,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: dayWidth),
                for (var hour = firstHour; hour < lastHour; hour++)
                  SizedBox(
                    width: hourWidth,
                    child: Text('${hour.toString().padLeft(2, '0')}:00'),
                  ),
              ],
            ),
            for (var day = 0; day < weekdays.length; day++)
              Row(
                children: [
                  SizedBox(
                    width: dayWidth,
                    child: Text(weekdays[day].substring(0, 3)),
                  ),
                  SizedBox(
                    width: (lastHour - firstHour) * hourWidth,
                    height: rowHeight,
                    child: Stack(
                      children: [
                        for (var hour = firstHour; hour < lastHour; hour++)
                          Positioned(
                            left: (hour - firstHour) * hourWidth,
                            top: 0,
                            bottom: 0,
                            child: VerticalDivider(
                              width: 1,
                              color: colors.outlineVariant,
                            ),
                          ),
                        for (final slot in slots)
                          if (slot['weekday'] == day) classBlock(slot),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
