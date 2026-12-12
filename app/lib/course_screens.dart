import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'update_tile.dart';

class CourseUpdates extends StatelessWidget {
  const CourseUpdates({super.key, required this.course, required this.updates});

  final Record course;
  final List<Record> updates;

  @override
  Widget build(BuildContext context) {
    final announcements = updates
        .where((row) => row['kind'] != 'resource')
        .toList();

    final items = <Widget>[
      SummaryCard(
        icon: Icons.menu_book_outlined,
        title: course['name'] as String,
      ),
      const SectionHeading('Course updates'),
    ];

    if (announcements.isEmpty) {
      items.add(const ListTile(subtitle: Text('No updates yet.')));
    } else {
      for (final announcement in announcements) {
        items.add(UpdateTile(update: announcement));
      }
    }

    for (final section in resourceSections.entries) {
      final sectionResources = updates
          .where((row) => row['category'] == section.key)
          .toList();
      items.add(const Divider());
      items.add(SectionHeading(section.value));

      if (sectionResources.isEmpty) {
        items.add(const ListTile(subtitle: Text('No links published.')));
      } else {
        for (final resource in sectionResources) {
          items.add(UpdateTile(update: resource));
        }
      }
    }

    return ListView(padding: const EdgeInsets.all(12), children: items);
  }
}

class RoutineScreen extends StatelessWidget {
  const RoutineScreen({
    super.key,
    required this.profile,
    required this.updates,
    required this.semester,
  });

  final Record profile;
  final List<Record> updates;
  final String? semester;

  @override
  Widget build(BuildContext context) {
    final weeklyClasses = updates
        .where((row) => row['kind'] == 'weekly' && row['semester'] == semester)
        .toList();
    final datedClasses = updates
        .where((row) => row['kind'] == 'class' && row['semester'] == semester)
        .toList();

    final items = <Widget>[
      SummaryCard(
        icon: Icons.calendar_month_outlined,
        title: '${profile['department']} · ${profile['session']}',
      ),
    ];

    if (weeklyClasses.isEmpty && datedClasses.isEmpty) {
      items.add(
        const ListTile(title: Text('No class routine is available yet.')),
      );
    }

    for (var dayIndex = 0; dayIndex < weekdays.length; dayIndex++) {
      final dayClasses = weeklyClasses
          .where((row) => row['weekday'] == dayIndex)
          .toList();
      if (dayClasses.isEmpty) continue;

      items.add(
        ExpansionTile(
          title: Text(weekdays[dayIndex]),
          initiallyExpanded: true,
          children: [
            for (final row in dayClasses)
              UpdateTile(update: row, showCourse: true),
          ],
        ),
      );
    }

    if (datedClasses.isNotEmpty) {
      items.add(const SectionHeading('Scheduled classes'));
      for (final row in datedClasses) {
        items.add(UpdateTile(update: row, showCourse: true));
      }
    }

    return ListView(padding: const EdgeInsets.all(12), children: items);
  }
}
