import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:class_manager/api.dart';
import 'package:class_manager/degree_data.dart';
import 'package:class_manager/main.dart';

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
  test('Sessions must match the 2022-23 format exactly', () {
    expect(validSession('2022-23'), isTrue);
    expect(validSession('2099-00'), isTrue);
    for (final invalid in ['2022-25', '2022-23extra', '2022/23', ' 2022-23']) {
      expect(validSession(invalid), isFalse);
    }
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
        return jsonResponse({'token': 'test-token', 'role': 'cr'}, 201);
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
        find.widgetWithText(TextFormField, 'Password'),
        'test-password',
      );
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
      });
      expect(find.text('Alex Student'), findsOneWidget);
      expect(find.text('Next exam'), findsOneWidget);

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
              'url': 'https://example.com/slides',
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
      expect(find.text('Midterm Exam'), findsOneWidget);
      expect(find.text('Extra Class'), findsOneWidget);

      await tester.tap(find.text('Courses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Circuits'));
      await tester.pumpAndSettle();
      expect(find.text('Course updates'), findsOneWidget);
      expect(find.text('Lecture Slides'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('No links published.'),
        200,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ).last,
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
              {'name': 'Pending Student', 'registration': '101', 'status': 'pending'},
              {'name': 'Approved Student', 'registration': '102', 'status': 'approved'},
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
          .last;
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
