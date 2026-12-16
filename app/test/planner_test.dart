import 'package:class_manager/api.dart';
import 'package:class_manager/planner.dart';
import 'package:class_manager/planner_data.dart';
import 'package:class_manager/routine_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const weekly = <String, dynamic>{
    'id': 1,
    'course_id': 2,
    'kind': 'weekly',
    'semester': 'S',
    'time': '09:00',
    'weekday': 0,
    'end_time': '10:00',
    'room': 'Lab',
    'instructor': 'Sam',
  };
  final sun = DateTime(2026, 12, 13);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'Sunday occurrences cross the year boundary, respect semesters and sort by time',
    () {
      final result = agenda(
        [
          weekly,
          {...weekly, 'semester': 'X'},
          {...weekly, 'time': '08:00'},
        ],
        'S',
        DateTime(2026, 12, 31),
        7,
      );
      expect(result.length, 2);
      expect(result.first['time'], '08:00');
      expect(result.last['date'], '2027-01-03');
      expect(weekly.containsKey('date'), false);
    },
  );
  test('Conflicts flag both classes, adjacent classes do not collide', () {
    Record second(String time) => {
      ...weekly,
      'id': 2,
      'time': time,
      'end_time': '11:00',
    };
    Map<String, String> hints(String time) =>
        scheduleHints(agenda([weekly, second(time)], 'S', sun, 1));
    expect(hints('09:30').values, ['Time conflict', 'Time conflict']);
    expect(hints('10:00'), isEmpty);
    expect(hints('10:20').values.single, '20 min break before');
  });
  test('Search combines tokens across fields', () {
    expect(matchesQuery(weekly, 'sam LAB'), isTrue);
    expect(matchesQuery(weekly, 'sam 101'), isFalse);
  });
  test('Spreadsheet export can be reimported and escapes formulas', () {
    final courses = <int, Record>{
      2: {'code': 'SWE 100'},
    };
    final text = routineSheet([weekly], courses);
    expect(
      parseRoutineSheet(text, courses).single,
      containsPair('room', 'Lab'),
    );
    expect(
      routineSheet([
        {...weekly, 'room': '=A1'},
      ], courses),
      contains("'=A1"),
    );
  });
  test('Planner writes stay ordered and separate by registration', () async {
    final a = PlannerData('001')
      ..saved.add('1')
      ..notes['1'] = 'test';
    final first = a.save();
    a.goal = 90;
    await Future.wait([first, a.save()]);
    final restored = PlannerData('001');
    await restored.load();
    expect(restored.notes['1'], 'test');
    expect(restored.goal, 90);
    final other = PlannerData('1');
    await other.load();
    expect(other.saved, isEmpty);
  });

  testWidgets(
    'Draft removal, undo and redo keep the original timetable intact',
    (tester) async {
      final data = <String, dynamic>{
        'semester': 'S',
        'courses': [
          {'id': 2, 'name': 'Lab', 'code': 'SWE 100'},
        ],
        'slots': [weekly],
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoutineDraft(
              account: Account(Api(), 'test', 'cr'),
              data: data,
            ),
          ),
        ),
      );
      Future<void> press(String tooltip) async {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
      }

      await press('Remove from draft');
      expect(find.text('No weekly classes on this day.'), findsOneWidget);
      await press('Undo edit');
      expect(find.byTooltip('Duplicate class'), findsOneWidget);
      await press('Redo edit');
      expect(find.byTooltip('Duplicate class'), findsNothing);
      expect(data['slots'], [weekly]);
    },
  );

  testWidgets(
    'Notes, assignment completion and notice status survive reopening',
    (tester) async {
      final base = {
        'course_id': 3,
        'date': '2025-03-05',
        'time': '09:00',
        'semester': 'S',
        'code': 'ABC',
        'course_name': 'Test',
      };
      final data = <String, dynamic>{
        'profile': {'registration': '123'},
        'semester': 'S',
        'updates': [
          {...base, 'id': 1, 'kind': 'assignment', 'title': 'Essay'},
          {...base, 'id': 2, 'kind': 'notice', 'title': 'Meeting'},
        ],
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Planner(data: data),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Library'));
      await tap(find.byTooltip('Update actions').first);
      await tap(find.text('Mark read'));
      await tap(find.byTooltip('Update actions').last);
      await tap(find.text('Mark done'));
      await tap(find.byTooltip('Update actions').last);
      await tap(find.text('Private note'));
      await tester.enterText(find.byType(TextFormField), 'Check citations');
      await tap(find.text('Save'));
      await tester.pumpWidget(const SizedBox.shrink());
      final restored = PlannerData('123');
      await restored.load();
      expect(restored.notes['3:1'], 'Check citations');
      expect(restored.read, contains('3:2'));
      expect(restored.done, contains('3:1'));
    },
  );

  testWidgets('Small screen planner saves bookmarks, tasks and supports undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = <String, dynamic>{
      'profile': {'registration': '001'},
      'semester': 'S',
      'updates': [
        {
          ...weekly,
          'code': 'SWE100',
          'course_name': 'Programming',
          'title': 'Workshop',
        },
        {
          'kind': 'resource',
          'url': 'https://example.org',
          'category': 'teacher',
          'id': 3,
          'course_id': 2,
          'title': 'Slides',
          'code': 'SWE100',
        },
      ],
    };
    await tester.pumpWidget(MaterialApp(home: Planner(data: data)));
    await tester.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Bookmark'));
    await tap(find.text('Library'));
    await tap(find.text('All'));
    await tap(find.text('Saved'));
    expect(find.text('Slides'), findsNothing);
    expect(find.text('Workshop'), findsOneWidget);
    await tap(find.byTooltip('Update actions'));
    await tap(find.text('Create task'));
    await tap(find.text('Save'));
    await tap(find.text('Tasks'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tap(find.byTooltip('Delete task'));
    await tap(find.text('Undo'));
    expect(find.text('SWE100 · Workshop'), findsOneWidget);
    await tap(find.text('Focus'));
    await tap(find.text('Start'));
    await tap(find.text('Pause'));
    await tester.pumpWidget(const SizedBox.shrink());
    final restored = PlannerData('001');
    await restored.load();
    expect(restored.tasks.single['title'], 'SWE100 · Workshop');
    expect(restored.saved, contains(rowKey({...weekly, 'id': 99})));
  });
}
