import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:class_manager/api.dart';
import 'package:class_manager/course_screens.dart';
import 'package:class_manager/degree_data.dart';
import 'package:class_manager/main.dart';
import 'package:class_manager/routine_editor.dart';
import 'package:class_manager/student_screen.dart';
import 'package:class_manager/update_tile.dart';
import 'package:class_manager/support_note.dart';

http.Response jsonResponse(Record data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> openApp(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler, {
  String? savedToken,
}) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({
    if (savedToken != null)
      'classManager.session.${base64Url.encode(utf8.encode(Api.baseUrl))}':
          savedToken,
  });
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ClassManager(
      preferences: preferences,
      api: Api(client: MockClient(handler)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Weekly classes line up and appear in start time order', (
    tester,
  ) async {
    Record weeklyClass(String time, String name) => {
      'kind': 'weekly',
      'title': 'Weekly class',
      'semester': 'Year 3, semester 1',
      'weekday': 0,
      'time': time,
      'code': 'SWE',
      'course_name': name,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoutineScreen(
            profile: const {'department': 'SWE', 'session': '2023-24'},
            semester: 'Year 3, semester 1',
            updates: [
              weeklyClass('10:00', 'AI'),
              weeklyClass('09:00', 'Database Management System'),
            ],
          ),
        ),
      ),
    );
    final first = tester.getTopLeft(find.text('Sunday at 09:00'));
    final second = tester.getTopLeft(find.text('Sunday at 10:00'));
    expect(first.dx, second.dx);
    expect(first.dy, lessThan(second.dy));
  });

  testWidgets('Update badges distinguish events in both themes', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final colors = <Color?>{};
      for (final kind in ['exam', 'assignment', 'class', 'weekly', 'notice']) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: SizedBox(
                width: 290,
                child: UpdateTile(
                  update: {
                    'kind': kind,
                    'title': 'Weekly class',
                    'weekday': 0,
                    'date': '2027-01-22',
                    'time': '10:00',
                    'end_time': '12:00',
                    'room': '830',
                    'instructor': 'SSC',
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = find.text(updateKinds[kind]!);
        expect(label, findsOneWidget);
        colors.add(tester.widget<Text>(label).style!.color);
        if (kind == 'weekly') {
          expect(find.text('Sunday at 10:00–12:00'), findsOneWidget);
          expect(find.text('SSC · Room 830'), findsOneWidget);
        }
      }
      expect(colors.length, 5);
    }
  });

  testWidgets('CR imports a timetable, previews it, and publishes once', (
    tester,
  ) async {
    Record? submitted;
    final client = MockClient((request) async {
      expect(request.url.path, '/cr/routine');
      if (request.method == 'POST') {
        submitted = jsonDecode(request.body) as Record;
        return jsonResponse({'ok': true});
      }
      return jsonResponse({
        'semester': 'Year 3, semester 1',
        'version': 'initial',
        'courses': [
          {'id': 4, 'code': 'SWE0619-3124', 'name': 'Database'},
        ],
        'slots': [],
      });
    });
    addTearDown(client.close);
    final account = Account(Api(client: client), 'token', 'cr');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoutineEditor(account: account),
                  ),
                ),
                child: const Text('Open editor'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste from spreadsheet'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'Sunday\tSWE 0619-3124\t11:00\t13:00\t830\tSSC',
    );
    await tester.tap(find.text('Replace draft and preview'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly timetable'), findsOneWidget);
    expect(submitted, isNull);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.textContaining('11:00–13:00'), findsOneWidget);
    await tester.tap(find.text('Publish routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    expect(submitted, {
      'version': 'initial',
      'slots': [
        {
          'weekday': 0,
          'course_id': 4,
          'time': '11:00',
          'end_time': '13:00',
          'room': '830',
          'instructor': 'SSC',
        },
      ],
    });
  });

  test('Upcoming updates shows the earliest five across kinds', () {
    Record item(String kind, int day, {String semester = 'current'}) => {
      'kind': kind,
      'date': '2030-01-${day.toString().padLeft(2, '0')}',
      'time': '14:00',
      'semester': semester,
    };
    final result = upcomingUpdates(
      [
        item('notice', 9),
        item('exam', 7),
        item('class', 6),
        item('assignment', 5),
        item('notice', 4),
        item('exam', 3),
        item('class', 1),
        item('resource', 2),
        item('weekly', 2),
        item('exam', 2, semester: 'old'),
      ],
      'current',
      DateTime(2030, 1, 2),
    );
    expect(result.map((row) => row['date']), [
      '2030-01-03',
      '2030-01-04',
      '2030-01-05',
      '2030-01-06',
      '2030-01-07',
    ]);
  });

  test('Sessions must match the 2022-23 format exactly', () {
    expect(validSession('2022-23'), isTrue);
    expect(validSession('2099-00'), isTrue);
    for (final invalid in ['2022-25', '2022-23extra', '2022/23', ' 2022-23']) {
      expect(validSession(invalid), isFalse);
    }
  });

  testWidgets('CR resets a forgotten password and saves the replacement code', (
    tester,
  ) async {
    await openApp(tester, (request) async {
      expect(request.url.path, '/cr/reset-password');
      expect(jsonDecode(request.body), {
        'department': 'SWE',
        'session': '2024-25',
        'recovery_code': '0123456789abcdef0123456789abcdef',
        'new_password': 'updated-test-password',
      });
      return jsonResponse({'recovery_code': 'replacement-code'});
    });
    await tester.tap(find.text('CR login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset CR password'), findsOneWidget);
    expect(find.text('Date of birth'), findsNothing);
    await tester.tap(find.text('Department').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('SWE').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Session (2022-23 format)').last,
      '2024-25',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Recovery code'),
      '0123456789abcdef0123456789abcdef',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New password'),
      'updated-test-password',
    );
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();
    expect(find.text('replacement-code'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(
      find.text('Password reset. Log in with your new password.'),
      findsOneWidget,
    );
  });

  testWidgets('Signed-in CR sets up recovery with the current password', (
    tester,
  ) async {
    await openApp(tester, (request) async {
      expect(request.headers['Authorization'], 'Bearer existing-cr');
      if (request.url.path == '/session') return jsonResponse({'role': 'cr'});
      if (request.url.path == '/cr/home') {
        return jsonResponse({
          'cohort': {
            'department': 'SWE',
            'session': '2024-25',
            'semester': 'Year 1, semester 1',
          },
          'courses': [],
        });
      }
      expect(request.url.path, '/cr/recovery');
      expect(jsonDecode(request.body), {
        'current_password': 'current-test-password',
      });
      return jsonResponse({'recovery_code': 'new-code'});
    }, savedToken: 'existing-cr');
    await tester.tap(find.text('Set up password recovery'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Current password'),
      'current-test-password',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('new-code'), findsOneWidget);
  });

  testWidgets('CR creates a fixed batch account', (tester) async {
    final paths = <String>[];
    await openApp(tester, (request) async {
      paths.add(request.url.path);
      if (request.url.path == '/signup/cr') {
        expect(jsonDecode(request.body), {
          'department': 'SWE',
          'session': '2024-25',
          'semester': 'Year 2, semester 2',
          'password': 'test-only-cr-password',
        });
        return jsonResponse({
          'token': 'test-token',
          'role': 'cr',
          'recovery_code': 'signup-code',
        }, 201);
      }
      expect(request.headers['Authorization'], 'Bearer test-token');
      return jsonResponse({
        'cohort': {
          'department': 'SWE',
          'session': '2024-25',
          'semester': 'Year 2, semester 2',
        },
        'courses': [],
      });
    });

    await tester.tap(find.text('CR login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create new account'));
    await tester.pumpAndSettle();
    expect(
      find.text('One CR account per department and session.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Department'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SWE').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Session (2022-23 format)'),
      '2024-25',
    );
    await tester.tap(find.text('Current semester'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year 2, semester 2').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'test-only-cr-password',
    );
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('signup-code'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(paths, ['/signup/cr', '/cr/home']);
    expect(find.text('SWE · 2024-25'), findsOneWidget);
    expect(find.text('Change password'), findsOneWidget);
  });

  testWidgets(
    'Refresh restores the student and fetches the department placeholders',
    (tester) async {
      int homeRefreshes = 0;
      await openApp(tester, (request) async {
        expect(request.headers['Authorization'], 'Bearer existing-session');
        if (request.url.path == '/session') {
          return jsonResponse({'role': 'student'});
        }
        homeRefreshes++;
        return jsonResponse({
          'profile': {
            'name': 'Student Name',
            'registration': '01',
            'department': 'CSE',
            'session': '2025-26',
          },
          'semester': null,
          'curriculum': [],
          'updates': [],
          'coming_soon': true,
        });
      }, savedToken: 'existing-session');

      expect(find.text('Coming soon'), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(homeRefreshes, 2);
      await tester.tap(find.text('Curriculum'));
      await tester.pumpAndSettle();
      expect(find.text('Curriculum for CSE is coming soon.'), findsOneWidget);
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark mode'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Dark mode'))).brightness,
        Brightness.dark,
      );
      expect(
        (await SharedPreferences.getInstance()).getBool('classManager.dark'),
        isTrue,
      );
    },
  );

  testWidgets(
    'Student signup validates fields and leads to course enrollment',
    (tester) async {
      Record? signup;
      Record? enrollment;
      bool pending = false;
      await openApp(tester, (request) async {
        if (request.url.path == '/signup') {
          if (!const bool.hasEnvironment('CLASS_MANAGER_API')) {
            expect(
              request.url.toString(),
              'https://class-manager-borno18-api.onrender.com/signup',
            );
          }
          signup = jsonDecode(request.body) as Record;
          return jsonResponse({
            'token': 'student-token',
            'role': 'student',
          }, 201);
        }
        if (request.url.path == '/student/courses/4/request') {
          enrollment = jsonDecode(request.body) as Record;
          pending = true;
          return jsonResponse({'ok': true}, 201);
        }
        expect(request.url.path, '/student/home');
        return jsonResponse({
          'profile': {
            'name': 'Alex Student',
            'registration': '0012',
            'department': 'SWE',
            'session': '2022-23',
          },
          'semester': 'Year 1, semester 1',
          'curriculum': [
            {
              'id': 4,
              'name': 'Circuits',
              'code': 'EEE101',
              'credits': 3,
              'semester': 'Year 1, semester 1',
              'status': pending ? 'pending' : null,
            },
          ],
          'updates': [],
        });
      });

      await tester.tap(find.text('Student login'));
      await tester.pumpAndSettle();
      expect(find.text('Log in'), findsOneWidget);
      await tester.tap(find.text('Create new account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Alex Student2!',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Registration number'),
        '00AB12',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Session (2022-23 format)'),
        '2022-25',
      );
      await tester.tap(find.text('Department'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SWE').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Date of birth'),
        '2003-01-02',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'test-password',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Choose a recovery code'),
        'QuietOrbit2027',
      );
      await tester.ensureVisible(find.byTooltip('Show password'));
      await tester.tap(find.byTooltip('Show password'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isFalse,
      );
      await tester.tap(find.byTooltip('Hide password'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Use consecutive years like 2022-23.'), findsOneWidget);
      expect(signup, isNull);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Session (2022-23 format)'),
        '2022-23',
      );
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(signup, {
        'name': 'Alex Student',
        'registration': '0012',
        'session': '2022-23',
        'department': 'SWE',
        'password': 'test-password',
        'birth_date': '2003-01-02',
        'recovery_code': 'QuietOrbit2027',
      });
      expect(find.text('Alex Student'), findsOneWidget);
      expect(find.text('Upcoming updates'), findsOneWidget);

      await tester.tap(find.text('Courses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enroll'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'SAMPLECODE');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(enrollment, {'code': 'SAMPLECODE'});
      expect(find.text('Pending'), findsOneWidget);
    },
  );

  testWidgets(
    'Student login shows updates, routine, profile without CGPA, and logs out',
    (tester) async {
      Record? loginPayload;
      bool loggedOut = false;

      await openApp(tester, (request) async {
        if (request.url.path == '/login/student') {
          loginPayload = jsonDecode(request.body) as Record;
          return jsonResponse({'token': 'student-token', 'role': 'student'});
        }
        if (request.url.path == '/logout') {
          loggedOut = true;
          return jsonResponse({'ok': true});
        }
        expect(request.url.path, '/student/home');
        return jsonResponse({
          'profile': {
            'name': 'Alex Student',
            'registration': '0012',
            'department': 'SWE',
            'session': '2022-23',
          },
          'semester': 'Year 1, semester 1',
          'curriculum': [
            {
              'id': 4,
              'name': 'Circuits',
              'code': 'EEE101',
              'credits': 3,
              'semester': 'Year 1, semester 1',
              'status': 'approved',
            },
          ],
          'updates': [
            {
              'id': 1,
              'course_id': 4,
              'code': 'EEE101',
              'course_name': 'Circuits',
              'semester': 'Year 1, semester 1',
              'kind': 'exam',
              'title': 'Midterm Exam',
              'date': '2099-03-01',
              'time': '10:00',
              'room': 'Room 301',
            },
            {
              'id': 2,
              'course_id': 4,
              'code': 'EEE101',
              'course_name': 'Circuits',
              'semester': 'Year 1, semester 1',
              'kind': 'weekly',
              'title': 'Weekly Lecture',
              'weekday': 1,
              'time': '09:00',
              'room': 'Room 201',
            },
            {
              'id': 3,
              'course_id': 4,
              'code': 'EEE101',
              'course_name': 'Circuits',
              'semester': 'Year 1, semester 1',
              'kind': 'class',
              'title': 'Extra Class',
              'date': '2099-03-02',
              'time': '11:00',
              'room': 'Room 202',
            },
            {
              'id': 4,
              'course_id': 4,
              'code': 'EEE101',
              'course_name': 'Circuits',
              'semester': 'Year 1, semester 1',
              'kind': 'resource',
              'title': 'Lecture Slides',
              'category': 'teacher',
              'url': 'https://drive.google.com/file/d/slides/view',
            },
          ],
        });
      });

      await tester.tap(find.text('Student login'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Registration number'),
        '0012',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'test-password',
      );
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();

      expect(loginPayload, {
        'registration': '0012',
        'password': 'test-password',
      });
      expect(find.text('Welcome back, Alex!'), findsOneWidget);
      expect(find.textContaining(supportEmail), findsNothing);
      expect(find.text('Midterm Exam'), findsOneWidget);
      expect(find.text('Extra Class'), findsOneWidget);

      await tester.tap(find.text('Courses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Circuits'));
      await tester.pumpAndSettle();
      expect(find.textContaining(supportEmail), findsNothing);
      expect(find.text('Course updates'), findsOneWidget);
      await tester.tap(find.text('Resources'));
      await tester.pumpAndSettle();
      expect(find.text('Lecture Slides'), findsOneWidget);
      expect(
        find.text('Open in Google Drive · drive.google.com'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('No links published.'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(find.text('No links published.'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Curriculum'));
      await tester.pumpAndSettle();
      expect(find.text('EEE101 · 3 credits'), findsOneWidget);

      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Estimated CGPA'), findsNothing);
      await tester.ensureVisible(find.text('Help & support'));
      await tester.tap(find.text('Help & support'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Class routine'));

      await tester.tap(find.text('Class routine'));
      await tester.pumpAndSettle();
      expect(find.text('Monday'), findsOneWidget);
      expect(find.text('Weekly Lecture'), findsOneWidget);
      expect(find.text('Scheduled classes'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Registration: 0012'), findsOneWidget);
      expect(find.text('Year 1, semester 1'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(loggedOut, isTrue);
      expect(find.text('Student login'), findsOneWidget);
    },
  );

  testWidgets(
    'CR login manages semester, password, enrollment requests, and updates',
    (tester) async {
      Record? crLoginPayload;
      String currentSemester = 'Year 1, semester 1';
      String? enrollmentCode;
      final memberActions = <String>[];
      Record? publishedUpdate;
      Record? editedUpdate;
      bool deletedUpdate = false;
      final updates = <Record>[];

      await openApp(tester, (request) async {
        final path = request.url.path;
        if (path == '/login/cr') {
          crLoginPayload = jsonDecode(request.body) as Record;
          return jsonResponse({'token': 'cr-token', 'role': 'cr'});
        }
        if (path == '/cr/home') {
          return jsonResponse({
            'cohort': {
              'department': 'SWE',
              'session': '2022-23',
              'semester': currentSemester,
            },
            'courses': [
              {
                'id': 4,
                'name': 'Circuits',
                'code': 'EEE101',
                'credits': 3,
                'semester': 'Year 1, semester 1',
              },
            ],
          });
        }
        if (path == '/cr/semester') {
          final body = jsonDecode(request.body) as Record;
          currentSemester = body['semester'] as String;
          return jsonResponse({'ok': true});
        }
        if (path == '/cr/password') {
          return jsonResponse({'ok': true});
        }
        if (path == '/cr/courses/4' && request.method == 'GET') {
          return jsonResponse({
            'course': {
              'id': 4,
              'name': 'Circuits',
              'code': 'EEE101',
              'semester': 'Year 1, semester 1',
              'enrollment_code': enrollmentCode,
            },
            'members': [
              {
                'name': 'Pending Student',
                'registration': '101',
                'status': 'pending',
              },
              {
                'name': 'Approved Student',
                'registration': '102',
                'status': 'approved',
              },
            ],
            'updates': updates,
          });
        }
        if (path == '/cr/courses/4/code') {
          enrollmentCode = 'ABCD1234EF';
          return jsonResponse({'code': enrollmentCode});
        }
        if (path == '/cr/courses/4/members/101') {
          final body = jsonDecode(request.body) as Record;
          memberActions.add(body['action'] as String);
          return jsonResponse({'ok': true});
        }
        if (path == '/cr/courses/4/updates' && request.method == 'POST') {
          publishedUpdate = jsonDecode(request.body) as Record;
          updates
            ..clear()
            ..add({'id': 10, ...publishedUpdate!});
          return jsonResponse({'ok': true}, 201);
        }
        if (path == '/cr/courses/4/updates/10' && request.method == 'POST') {
          editedUpdate = jsonDecode(request.body) as Record;
          updates
            ..clear()
            ..add({'id': 10, ...editedUpdate!});
          return jsonResponse({'ok': true});
        }
        if (path == '/cr/courses/4/updates/10' && request.method == 'DELETE') {
          deletedUpdate = true;
          updates.clear();
          return jsonResponse({'ok': true});
        }
        return jsonResponse({'error': 'Unexpected path: $path'}, 404);
      });

      await tester.tap(find.text('CR login'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Department'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SWE').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Session (2022-23 format)'),
        '2022-23',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'cr-secret-pw',
      );
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();

      expect(crLoginPayload, {
        'department': 'SWE',
        'session': '2022-23',
        'password': 'cr-secret-pw',
      });

      for (final label in [
        'Change current semester',
        'Change password',
        'Set up password recovery',
      ]) {
        final button = find.widgetWithText(FilledButton, label);
        final surface = find.descendant(
          of: button,
          matching: find.byType(Material),
        );
        final colors = Theme.of(tester.element(button)).colorScheme;
        expect(tester.widget<Material>(surface).color, colors.secondaryContainer);
      }

      await tester.tap(find.text('Change current semester'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Year 1, semester 1').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Year 1, semester 2').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Current semester: Year 1, semester 2'), findsOneWidget);

      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Current password'),
        'cr-secret-pw',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        'short',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Password must include at least 8 characters.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        'new-cr-secret-pw',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Password changed.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Circuits'));
      await tester.pumpAndSettle();

      expect(find.text('Generate a code to open enrollment.'), findsOneWidget);
      await tester.tap(find.text('Generate code'));
      await tester.pumpAndSettle();
      expect(find.text('ABCD1234EF'), findsOneWidget);
      expect(find.text('Replace enrollment code'), findsOneWidget);

      await tester.tap(find.byTooltip('Approve request'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Decline request'));
      await tester.pumpAndSettle();
      expect(memberActions, ['approve', 'decline']);

      final courseListScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Publish course update'),
        200,
        scrollable: courseListScrollable,
      );
      await tester.drag(courseListScrollable, const Offset(0, -100));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish course update'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Class').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resource').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title or topic'),
        'Course Syllabus',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Web address'),
        'https://example.com/syllabus',
      );
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();

      expect(publishedUpdate, {
        'title': 'Course Syllabus',
        'category': 'teacher',
        'url': 'https://example.com/syllabus',
        'kind': 'resource',
      });
      await tester.scrollUntilVisible(
        find.text('Course Syllabus'),
        200,
        scrollable: courseListScrollable,
      );
      await tester.drag(courseListScrollable, const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(find.text('Course Syllabus'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byTooltip('Edit update'),
        200,
        scrollable: courseListScrollable,
      );
      await tester.drag(courseListScrollable, const Offset(0, -100));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit update'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title or topic'),
        'Updated Syllabus',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(editedUpdate?['title'], 'Updated Syllabus');
      expect(find.text('Updated Syllabus'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byTooltip('Delete update'),
        200,
        scrollable: courseListScrollable,
      );
      await tester.drag(courseListScrollable, const Offset(0, -100));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete update'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(deletedUpdate, isTrue);
      expect(find.text('Updated Syllabus'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Add weekly class'),
        -200,
        scrollable: courseListScrollable,
      );
      await tester.tap(find.text('Add weekly class'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title or topic'),
        'Lab session',
      );
      await tester.tap(find.text('Sunday').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tuesday').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Time'),
        '10:30',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Room, venue, or submission location',
        ),
        'Lab 1',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(publishedUpdate, {
        'title': 'Lab session',
        'kind': 'weekly',
        'weekday': 2,
        'time': '10:30',
        'room': 'Lab 1',
      });
      expect(find.text('Lab session'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit weekly class'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Time'),
        '11:30',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(editedUpdate?['time'], '11:30');
      await tester.tap(find.byTooltip('Delete weekly class'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Lab session'), findsNothing);
    },
  );

  testWidgets('Session restore clears 401 tokens', (tester) async {
    await openApp(tester, (request) async {
      expect(request.url.path, '/session');
      return jsonResponse({'error': 'Expired'}, 401);
    }, savedToken: 'expired-token');

    expect(find.text('Student login'), findsOneWidget);
  });

  testWidgets('Session restore retries server errors', (tester) async {
    int sessionCalls = 0;
    await openApp(tester, (request) async {
      if (request.url.path == '/session') {
        sessionCalls++;
        if (sessionCalls == 1) {
          return jsonResponse({'error': 'Temporary outage'}, 500);
        }
        return jsonResponse({'role': 'cr'});
      }
      return jsonResponse({
        'cohort': {
          'department': 'SWE',
          'session': '2022-23',
          'semester': 'Year 1, semester 1',
        },
        'courses': [],
      });
    }, savedToken: 'valid-token');

    expect(find.text('Temporary outage'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(sessionCalls, 2);
    expect(find.text('CR dashboard'), findsOneWidget);
  });
}
