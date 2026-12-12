import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'manage_course_screen.dart';
import 'routine_editor.dart';
import 'server_widgets.dart';
import 'student_recovery.dart' show showRecoveryCode;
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

  String? validateNewPassword(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Password must include at least 8 characters.';
    }
    if (value.length < 8 || value.length > 128) {
      return 'Password must include at least 8 characters.';
    }
    return null;
  }

  Future<void> managePassword(
    BuildContext context, {
    required bool changePassword,
  }) async {
    String? code;
    final fields = <String, dynamic>{};
    final saved = await editOnServer(
      context,
      title: changePassword ? 'Change password' : 'Set up password recovery',
      children: [
        const Text(
          'This will generate a new CR recovery code and invalidate the old one.',
        ),
        const SizedBox(height: 12),
        textEntry(
          'Current password',
          (value) => fields['current_password'] = value,
          password: true,
        ),
        if (changePassword)
          textEntry(
            'New password',
            (value) => fields['new_password'] = value,
            password: true,
            validator: validateNewPassword,
          ),
      ],
      save: () async {
        final path = changePassword ? '/cr/password' : '/cr/recovery';
        final result = await account.post(path, fields);
        code = result['recovery_code'] as String?;
        return result;
      },
    );
    if (!saved || !context.mounted) return;
    if (code != null) await showRecoveryCode(context, code!, cr: true);
    if (changePassword && context.mounted) {
      showMessage(context, 'Password changed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('CR dashboard'),
        actions: [
          IconButton(
            onPressed: () => showSupportDialog(context),
            tooltip: 'Help & support',
            icon: const Icon(Icons.help_outline),
          ),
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
          final department = cohort['department'] as String;
          final session = cohort['session'] as String;
          final currentSemester = cohort['semester'] as String;
          final courses = records(data, 'courses');
          final comingSoon = data['coming_soon'] == true;

          final orderedTerms = [
            currentSemester,
            ...semesters.where((term) => term != currentSemester),
            'Electives',
          ];

          final items = <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Welcome back, CR!',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SummaryCard(
              icon: Icons.groups_outlined,
              title: '$department · $session',
              subtitle: 'Current semester: $currentSemester',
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
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () => managePassword(context, changePassword: true),
              child: const Text('Change password'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () => managePassword(context, changePassword: false),
              child: const Text('Set up password recovery'),
            ),
            if (!comingSoon &&
                courses.any(
                  (course) => course['semester'] == currentSemester,
                )) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoutineEditor(account: account),
                  ),
                ),
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Edit batch routine'),
              ),
            ],
            const Divider(),
          ];

          if (comingSoon) {
            items.add(
              const ListTile(
                title: Text('Coming soon'),
                subtitle: Text(
                  'Course management for this department is coming soon.',
                ),
              ),
            );
          }

          for (final term in orderedTerms) {
            final termCourses = courses
                .where((course) => course['semester'] == term)
                .toList();
            if (termCourses.isEmpty) continue;

            items.add(
              ExpansionTile(
                key: ValueKey(term),
                title: Text(term),
                initiallyExpanded: term == currentSemester,
                children: [
                  for (final course in termCourses)
                    ListTile(
                      title: Text(course['name'] as String),
                      subtitle: Text(
                        '${course['code']} · ${course['credits']} credits',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        final courseId = course['id'] as int;
                        Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ManageCourseScreen(
                              account: account,
                              id: courseId,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          }

          return ListView(padding: const EdgeInsets.all(16), children: items);
        },
      ),
    );
  }
}
