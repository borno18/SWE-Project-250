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
    const updateSections = {
      'class': 'Classes',
      'weekly': 'Weekly classes',
      'exam': 'Exams',
      'assignment': 'Assignments',
      'notice': 'Notices',
    };
    final history = <Widget>[const SectionHeading('Course updates')];
    for (final section in updateSections.entries) {
      final entries = updates
          .where((row) => row['kind'] == section.key)
          .toList();
      if (entries.isEmpty) continue;
      history.add(SectionHeading(section.value));
      for (final update in entries.reversed) {
        history.add(UpdateTile(update: update));
      }
    }
    if (history.length == 1) {
      history.add(const ListTile(title: Text('No updates yet.')));
    }

    final resources = <Widget>[];
    for (final section in resourceSections.entries) {
      final links = updates
          .where((row) => row['category'] == section.key)
          .toList();
      resources.add(SectionHeading(section.value));
      if (links.isEmpty) {
        resources.add(const ListTile(title: Text('No links published.')));
      }
      for (final link in links.reversed) {
        resources.add(UpdateTile(update: link));
      }
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: SummaryCard(
              icon: Icons.menu_book_outlined,
              title: course['name'] as String,
            ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Updates'),
              Tab(text: 'Resources'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                ListView(padding: const EdgeInsets.all(12), children: history),
                ListView(
                  padding: const EdgeInsets.all(12),
                  children: resources,
                ),
              ],
            ),
          ),
        ],
      ),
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
      final dayClasses =
          weeklyClasses.where((row) => row['weekday'] == dayIndex).toList()
            ..sort(
              (a, b) => (a['time'] as String).compareTo(b['time'] as String),
            );
      if (dayClasses.isEmpty) continue;

      items.add(
        ExpansionTile(
          title: Text(weekdays[dayIndex]),
          initiallyExpanded: true,
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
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
