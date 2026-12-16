import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'degree_data.dart';

String dateKey(DateTime day) => day.toIso8601String().split('T').first;
// Publishing the routine replaces all weekly IDs, even for unchanged slots.
String rowKey(Record row) => row['kind'] == 'weekly'
    ? "${row['course_id']}:weekly:${row['weekday']}:${row['time']}"
    : "${row['course_id']}:${row['id']}";

bool matchesQuery(Record row, String query) {
  final text = [
    'code',
    'name',
    'course_name',
    'title',
    'room',
    'instructor',
    'url',
    'registration',
  ].map((field) => row[field] ?? '').join(' ').toLowerCase();
  return query.trim().toLowerCase().split(RegExp(r'\s+')).every(text.contains);
}

DateTime? startOf(Record row) =>
    DateTime.tryParse("${row['date']}T${row['time']}");

List<Record> agenda(
  List<Record> rows,
  String? semester,
  DateTime day,
  int days,
) {
  final result = <Record>[];
  for (var i = 0; i < days; i++) {
    final date = DateTime(day.year, day.month, day.day + i);
    final key = dateKey(date);
    for (final row in rows) {
      if (row['semester'] != semester || semester == null) continue;
      if (row['kind'] == 'weekly'
          ? row['weekday'] == date.weekday % 7
          : row['date'] == key) {
        final entry = {...row, 'date': key};
        if (startOf(entry) != null) result.add(entry);
      }
    }
  }
  return result..sort((a, b) => startOf(a)!.compareTo(startOf(b)!));
}

String relativeTime(DateTime start, DateTime now) {
  final mins = start.difference(now).inMinutes;
  if (mins.abs() < 1) return 'Now';
  final duration = mins.abs() < 60
      ? '${mins.abs()} min'
      : mins.abs() < 1440
      ? '${mins.abs() ~/ 60}h ${mins.abs() % 60}m'
      : '${mins.abs() ~/ 1440}d ${(mins.abs() ~/ 60) % 24}h';
  return mins < 0 ? '$duration ago' : 'In $duration';
}

// A dated class or exam without an end time occupies its start minute only.
Map<String, String> scheduleHints(List<Record> rows) {
  final hints = <String, String>{};
  DateTime? end;
  Record? previous;
  String key(Record r) => "${rowKey(r)}@${r['date']}";
  for (final row in rows) {
    if (!{'class', 'weekly', 'exam'}.contains(row['kind'])) continue;
    final start = startOf(row)!;
    final finish =
        DateTime.tryParse("${row['date']}T${row['end_time']}") ?? start;
    if (previous != null && previous['date'] == row['date']) {
      if (start.isBefore(end!) || start == startOf(previous)) {
        hints[key(previous)] = hints[key(row)] = 'Time conflict';
      } else if (previous['end_time'] != null && start.isAfter(end)) {
        hints[key(row)] = '${start.difference(end).inMinutes} min break before';
      }
    }
    if (end == null || !finish.isBefore(end)) {
      end = finish;
      previous = row;
    }
  }
  return hints;
}

String summary(Record row) => [
  row['code'],
  row['title'],
  row['date'] ?? (row['weekday'] == null ? null : weekdays[row['weekday']]),
  row['time'],
  row['room'],
  row['url'],
].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

class PlannerData {
  PlannerData(String registration)
    : key =
          'classync.plan.${base64Url.encode(utf8.encode(jsonEncode([Api.baseUrl, registration])))}';
  final String key;
  static const storage = FlutterSecureStorage();
  final saved = <String>{}, done = <String>{}, read = <String>{};
  final notes = <String, String>{};
  final tasks = <Record>[];
  final minutes = <String, int>{};
  int goal = 60;

  Future<void> load() async {
    final raw = await storage.read(key: key);
    if (raw == null) return;
    final data = jsonDecode(raw) as Record;
    saved.addAll((data['saved'] as List).cast<String>());
    done.addAll((data['done'] as List).cast<String>());
    read.addAll((data['read'] as List).cast<String>());
    notes.addAll(Map<String, String>.from(data['notes']));
    tasks.addAll(records(data, 'tasks'));
    minutes.addAll(Map<String, int>.from(data['minutes']));
    goal = data['goal'];
  }

  Future<void> pending = Future.value();
  Future<void> save() {
    final value = jsonEncode({
      'saved': saved.toList(),
      'done': done.toList(),
      'read': read.toList(),
      'tasks': tasks,
      'notes': notes,
      'minutes': minutes,
      'goal': goal,
    });
    final write = pending.then((_) => storage.write(key: key, value: value));
    pending = write.catchError((Object _) {});
    return write;
  }
}
