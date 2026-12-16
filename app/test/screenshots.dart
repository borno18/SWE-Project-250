// Run from app/ with flutter test test/screenshots.dart.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:class_manager/app_theme.dart';
import 'package:class_manager/planner.dart';
import 'package:class_manager/planner_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Render README previews with fictional course data', (
    tester,
  ) async {
    final root = Platform.environment['FLUTTER_ROOT']!;
    for (final (family, file) in [
      ('Roboto', 'roboto-regular.ttf'),
      ('MaterialIcons', 'materialicons-regular.otf'),
    ]) {
      final loader = FontLoader(family)
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                '$root/bin/cache/artifacts/material_fonts/$file',
              ).readAsBytesSync(),
            ),
          ),
        );
      await loader.load();
    }
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    final now = DateTime.now();
    String day(int offset) =>
        dateKey(DateTime(now.year, now.month, now.day + offset));
    final plan = PlannerData('demo');
    for (final (i, title) in [
      'Trace the merge sort example',
      'Review joins before the lab',
      'Finish the ER diagram',
      'Read chapter four',
      'Submit the prototype',
    ].indexed) {
      plan.tasks.add({
        'title': title,
        'date': day(i),
        'priority': i == 0,
        'done': i >= 3,
      });
      plan.minutes[day(-i)] = [50, 25, 60, 15, 40][i];
    }
    await plan.save();
    final shared = {
      'semester': 'S',
      'course_id': 1,
      'code': 'SWE 211',
      'course_name': 'Data structures',
    };
    final data = <String, dynamic>{
      'profile': {'registration': 'demo'},
      'semester': 'S',
      'updates': [
        {
          ...shared,
          'kind': 'weekly',
          'weekday': (now.weekday + 1) % 7,
          'time': '09:00',
          'end_time': '10:30',
          'id': 1,
          'room': 'Lab 2',
          'title': 'Sorting workshop',
        },
        {
          ...shared,
          'code': 'SWE 223',
          'course_name': 'Database systems',
          'kind': 'exam',
          'date': day(1),
          'time': '11:00',
          'id': 2,
          'room': '302',
          'title': 'Relational algebra quiz',
        },
        {
          ...shared,
          'kind': 'assignment',
          'date': day(2),
          'time': '21:00',
          'id': 3,
          'title': 'Submit the lab report',
        },
        {
          ...shared,
          'kind': 'notice',
          'date': day(3),
          'time': '15:00',
          'id': 4,
          'title': 'Project groups meet',
        },
      ],
    };
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light, null),
          home: Planner(data: data),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final name in ['Agenda', 'Tasks', 'Focus']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('../docs/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
