import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'cgpa_screen.dart';
import 'course_screens.dart';
import 'degree_data.dart';
import 'server_widgets.dart';
import 'support_note.dart';
import 'update_tile.dart';

class StudentScreen extends StatefulWidget {
  const StudentScreen({
    super.key,
    required this.account,
    required this.darkMode,
    required this.onThemeChanged,
    required this.onLogout,
  });

  final Account account;
  final bool darkMode;
  final ValueChanged<bool> onThemeChanged;
  final VoidCallback onLogout;

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  int tab = 0;
  Future<Record> load() => widget.account.get('/student/home');

  void open(String title, Widget body) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          bottomNavigationBar: const SupportNote(),
          appBar: AppBar(title: Text(title)),
          body: body,
        ),
      ),
    );
  }

  Future<void> enroll(Record course, VoidCallback refresh) async {
    String code = '';
    final saved = await editOnServer(
      context,
      title: 'Enroll in ${course['code']}',
      action: 'Send request',
      children: [
        const Text('Enter the enrollment code from your CR.'),
        const SizedBox(height: 12),
        textEntry('Enrollment code', (value) => code = value),
      ],
      save: () => widget.account.post(
        '/student/courses/${course['id']}/request',
        {'code': code},
      ),
    );
    if (saved && mounted) {
      refresh();
      showMessage(context, 'Request sent to your CR.');
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = ['Dashboard', 'Courses', 'Curriculum', 'Menu'];
    return ServerView(
      load: load,
      refreshOnResume: true,
      errorShell: (body) => Scaffold(
        bottomNavigationBar: const SupportNote(),
        appBar: AppBar(
          title: const Text('Classync'),
          actions: [
            IconButton(
              onPressed: widget.onLogout,
              tooltip: 'Log out',
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: body,
      ),
      builder: (data, refresh) => buildHome(data, refresh, tabs),
    );
  }

  Widget buildHome(Record data, VoidCallback refresh, List<String> tabs) {
    final profile = data['profile'] as Record;
    final comingSoon = data['coming_soon'] == true;
    final semester = data['semester'] as String?;
    final curriculum = records(data, 'curriculum');
    final updates = records(data, 'updates');
    final current = curriculum
        .where((course) => course['semester'] == semester)
        .toList();
    final approved = curriculum
        .where((course) => course['status'] == 'approved')
        .toList();
    final pages = [
      dashboard(profile, semester, updates, comingSoon),
      comingSoon
          ? comingSoonPage(profile, 'Courses')
          : coursesPage(current, approved, updates, refresh),
      comingSoon
          ? comingSoonPage(profile, 'Curriculum')
          : curriculumPage(profile, curriculum, semester),
      menu(profile, current, updates, semester, comingSoon),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[tab]),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: widget.onLogout,
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: pages[tab],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SupportNote(padBottom: false),
          NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (index) {
              setState(() => tab = index);
              refresh();
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder),
                label: 'Courses',
              ),
              NavigationDestination(
                icon: Icon(Icons.school_outlined),
                selectedIcon: Icon(Icons.school),
                label: 'Curriculum',
              ),
              NavigationDestination(icon: Icon(Icons.menu), label: 'Menu'),
            ],
          ),
        ],
      ),
    );
  }

  Widget comingSoonPage(Record profile, String section) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SummaryCard(
          icon: Icons.school_outlined,
          title: '${profile['department']} · ${profile['session']}',
        ),
        ListTile(
          title: const Text('Coming soon'),
          subtitle: Text(
            '$section for ${profile['department']} is coming soon.',
          ),
        ),
      ],
    );
  }

  Widget dashboard(
    Record profile,
    String? semester,
    List<Record> updates,
    bool comingSoon,
  ) {
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SummaryCard(
          icon: Icons.person_outline,
          title: profile['name'] as String,
          subtitle:
              '${profile['department']} · ${profile['session']}\n'
              'Registration: ${profile['registration']}\n${semester ?? 'Semester not set'}',
        ),
        if (comingSoon)
          const ListTile(
            title: Text('Coming soon'),
            subtitle: Text('This department’s dashboard is coming soon.'),
          ),
        if (!comingSoon && semester == null)
          const ListTile(
            title: Text(
              'Your CR has not set a running semester for this department and session.',
            ),
          ),
        if (!comingSoon)
          for (final kind in ['exam', 'assignment', 'class'])
            nextUpdate(kind, semester, updates, now),
      ],
    );
  }

  Widget nextUpdate(
    String kind,
    String? semester,
    List<Record> updates,
    DateTime now,
  ) {
    final next = updates.where((row) {
      if (row['kind'] != kind || row['semester'] != semester) return false;
      final when = DateTime.tryParse('${row['date']}T${row['time']}');
      return when != null && !when.isBefore(now);
    }).firstOrNull;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading('Next ${updateKinds[kind]!.toLowerCase()}'),
          if (next == null)
            const ListTile(title: Text('Nothing scheduled.'))
          else
            UpdateTile(update: next, showCourse: true),
        ],
      ),
    );
  }

  Widget coursesPage(
    List<Record> current,
    List<Record> approved,
    List<Record> updates,
    VoidCallback refresh,
  ) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeading('Enrolled courses'),
        if (approved.isEmpty)
          const ListTile(
            subtitle: Text('Your approved courses will appear here.'),
          ),
        for (final course in approved)
          ListTile(
            title: Text(course['name'] as String),
            subtitle: Text('${course['code']} · ${course['semester']}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(
              course['code'] as String,
              CourseUpdates(
                course: course,
                updates: updates
                    .where((row) => row['course_id'] == course['id'])
                    .toList(),
              ),
            ),
          ),
        const Divider(),
        const SectionHeading('Running semester'),
        if (current.isEmpty)
          const ListTile(
            subtitle: Text('No courses available for enrollment.'),
          ),
        for (final course in current.where(
          (course) => course['status'] != 'approved',
        ))
          ListTile(
            title: Text(course['name'] as String),
            subtitle: Text('${course['code']} · ${course['credits']} credits'),
            trailing: course['status'] == 'pending'
                ? const Text('Pending')
                : TextButton(
                    onPressed: () => enroll(course, refresh),
                    child: const Text('Enroll'),
                  ),
          ),
      ],
    );
  }

  Widget curriculumPage(
    Record profile,
    List<Record> curriculum,
    String? currentSemester,
  ) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        SummaryCard(
          icon: Icons.school_outlined,
          title: '${profile['department']} · ${profile['session']}',
        ),
        if (curriculum.isEmpty)
          const ListTile(
            title: Text('No curriculum published for your session.'),
          ),
        for (final term in [...semesters, 'Electives'])
          if (curriculum.any((course) => course['semester'] == term))
            ExpansionTile(
              title: Text(term),
              initiallyExpanded: term == currentSemester,
              children: [
                for (final course in curriculum.where(
                  (course) => course['semester'] == term,
                ))
                  ListTile(
                    title: Text(course['name'] as String),
                    subtitle: Text(
                      '${course['code']} · ${course['credits']} credits',
                    ),
                  ),
              ],
            ),
      ],
    );
  }

  Widget menu(
    Record profile,
    List<Record> current,
    List<Record> updates,
    String? semester,
    bool comingSoon,
  ) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeading('Appearance'),
        SwitchListTile(
          secondary: const Icon(Icons.dark_mode_outlined),
          title: const Text('Dark mode'),
          value: widget.darkMode,
          onChanged: widget.onThemeChanged,
        ),
        const SectionHeading('Shortcuts'),
        ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: const Text('Class routine'),
          onTap: () => open(
            'Class routine',
            comingSoon
                ? comingSoonPage(profile, 'Class routine')
                : RoutineScreen(
                    profile: profile,
                    updates: updates,
                    semester: semester,
                  ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.calculate_outlined),
          title: const Text('Estimated CGPA'),
          onTap: () => comingSoon
              ? open(
                  'Estimated CGPA',
                  comingSoonPage(profile, 'Estimated CGPA'),
                )
              : Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CgpaScreen(
                      courses: [
                        for (final row in current)
                          Course(
                            row['code'] as String,
                            row['name'] as String,
                            (row['credits'] as num).toDouble(),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        const SectionHeading('Account'),
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text('Profile'),
          onTap: () => open(
            'Profile',
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SummaryCard(
                  icon: Icons.person_outline,
                  title: profile['name'] as String,
                  subtitle: 'Registration: ${profile['registration']}',
                ),
                for (final entry in {
                  'Department': profile['department'] as String,
                  'Session': profile['session'] as String,
                  'Current semester': semester ?? 'Semester not set',
                }.entries)
                  ListTile(title: Text(entry.key), subtitle: Text(entry.value)),
              ],
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Log out'),
          onTap: widget.onLogout,
        ),
      ],
    );
  }
}
