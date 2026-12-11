import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'manage_course_screen.dart';
import 'server_widgets.dart';
import 'support_note.dart';

Map<String, String> _semesterChoices(Iterable<String> values) => {
  for (final value in values) value: value,
};

class CrDashboard extends StatelessWidget {
  const CrDashboard({super.key, required this.account, required this.onLogout});

  final Account account;
  final VoidCallback onLogout;

  Future<void> changeSemester(
    BuildContext context,
    Record cohort,
    VoidCallback refresh,
  ) async {
    String semester = cohort['semester'] as String;
    final saved = await editOnServer(
      context,
      title: 'Change current semester',
      children: [
        dropdownEntry(
          'Current semester',
          _semesterChoices(semesters),
          initial: semester,
          saved: (value) => semester = value!,
        ),
      ],
      save: () => account.post('/cr/semester', {'semester': semester}),
    );
    if (saved && context.mounted) refresh();
  }

  Future<void> changePassword(BuildContext context) async {
    final fields = <String, dynamic>{};
    final saved = await editOnServer(
      context,
      title: 'Change password',
      children: [
        textEntry(
          'Current password',
          (value) => fields['current_password'] = value,
          password: true,
        ),
        textEntry(
          'New password',
          (value) => fields['new_password'] = value,
          password: true,
          validator: (value) =>
              value == null ||
                  value.trim().isEmpty ||
                  value.length < 8 ||
                  value.length > 128
              ? 'Password must include at least 8 characters.'
              : null,
        ),
      ],
      save: () => account.post('/cr/password', fields),
    );
    if (saved && context.mounted) showMessage(context, 'Password changed.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SupportNote(),
      appBar: AppBar(
        title: const Text('CR dashboard'),
        actions: [
          IconButton(
            onPressed: onLogout,
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ServerView(
        load: () => account.get('/cr/home'),
        builder: (data, refresh) {
          final cohort = data['cohort'] as Record;
          final current = cohort['semester'] as String;
          final courses = records(data, 'courses');
          final comingSoon = data['coming_soon'] == true;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SummaryCard(
                icon: Icons.groups_outlined,
                title: '${cohort['department']} · ${cohort['session']}',
                subtitle: 'Current semester: $current',
                trailing: IconButton(
                  onPressed: refresh,
                  tooltip: 'Refresh batch',
                  icon: const Icon(Icons.refresh),
                ),
              ),
              FilledButton.tonal(
                onPressed: () => changeSemester(context, cohort, refresh),
                child: const Text('Change current semester'),
              ),
              TextButton(
                onPressed: () => changePassword(context),
                child: const Text('Change password'),
              ),
              const Divider(),
              if (comingSoon)
                const ListTile(
                  title: Text('Coming soon'),
                  subtitle: Text(
                    'Course management for this department is coming soon.',
                  ),
                ),
              for (final term in [
                current,
                ...semesters.where((term) => term != current),
                'Electives',
              ])
                if (courses.any((course) => course['semester'] == term))
                  ExpansionTile(
                    key: ValueKey(term),
                    title: Text(term),
                    initiallyExpanded: term == current,
                    children: [
                      for (final course in courses.where(
                        (course) => course['semester'] == term,
                      ))
                        ListTile(
                          title: Text(course['name'] as String),
                          subtitle: Text(
                            '${course['code']} · ${course['credits']} credits',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ManageCourseScreen(
                                account: account,
                                id: course['id'] as int,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
            ],
          );
        },
      ),
    );
  }
}
