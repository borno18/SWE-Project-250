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
    final announcements = updates.where((row) => row['kind'] != 'resource');
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        SummaryCard(
          icon: Icons.menu_book_outlined,
          title: course['name'] as String,
        ),
        const SectionHeading('Course updates'),
        if (announcements.isEmpty)
          const ListTile(subtitle: Text('No updates yet.')),
        for (final announcement in announcements)
          UpdateTile(update: announcement),
        for (final section in resourceSections.entries) ...[
          const Divider(),
          SectionHeading(section.value),
          if (!updates.any((row) => row['category'] == section.key))
            const ListTile(subtitle: Text('No links published.')),
          for (final resource in updates.where(
            (row) => row['category'] == section.key,
          ))
            UpdateTile(update: resource),
        ],
      ],
    );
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
    final weekly = updates.where(
      (row) => row['kind'] == 'weekly' && row['semester'] == semester,
    );
    final dated = updates.where(
      (row) => row['kind'] == 'class' && row['semester'] == semester,
    );
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        SummaryCard(
          icon: Icons.calendar_month_outlined,
          title: '${profile['department']} · ${profile['session']}',
        ),
        if (weekly.isEmpty && dated.isEmpty)
          const ListTile(title: Text('No class routine is available yet.')),
        for (var day = 0; day < weekdays.length; day++)
          if (weekly.any((row) => row['weekday'] == day))
            ExpansionTile(
              title: Text(weekdays[day]),
              initiallyExpanded: true,
              children: [
                for (final row in weekly.where((row) => row['weekday'] == day))
                  UpdateTile(update: row, showCourse: true),
              ],
            ),
        if (dated.isNotEmpty) const SectionHeading('Scheduled classes'),
        for (final row in dated) UpdateTile(update: row, showCourse: true),
      ],
    );
  }
}
