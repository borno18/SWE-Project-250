import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:class_manager/api.dart';
import 'package:class_manager/cgpa_screen.dart';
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

  testWidgets('Calculator weights projected grades by course credits', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CgpaScreen(courses: [Course('TEST101', 'Sample course', 3)]),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Completed credits used in your CGPA'),
      '9',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Current CGPA'),
      '3',
    );
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A+').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calculate'));
    await tester.pumpAndSettle();
    expect(find.text('Estimated CGPA: 3.25'), findsOneWidget);
  });
}
