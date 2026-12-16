import 'package:flutter/material.dart';

import 'api.dart';
import 'app_theme.dart';
import 'course_screens.dart';
import 'degree_data.dart';
import 'planner.dart';
import 'planner_data.dart';
import 'server_widgets.dart';
import 'support_note.dart';
import 'student_recovery.dart';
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
  int selectedTabIndex = 0;
  String query = '';
  String status = 'All';
  Future<Record> load() => widget.account.get('/student/home');

  void open(String title, Widget body) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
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
    return ServerView(
      load: load,
      refreshOnResume: true,
      errorShell: (body) => Scaffold(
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
      builder: buildHome,
    );
  }

  Widget buildHome(Record data, VoidCallback refresh) {
    const tabs = ['Dashboard', 'Courses', 'Curriculum', 'Menu'];
    final profile = data['profile'] as Record;
    final comingSoon = data['coming_soon'] == true;
    final semester = data['semester'] as String?;
    final curriculum = records(data, 'curriculum');
    final updates = records(data, 'updates');
    final currentSemesterCourses = curriculum
        .where((course) => course['semester'] == semester)
        .toList();
    final approvedCourses = curriculum
        .where((course) => course['status'] == 'approved')
        .toList();

    final pages = [
      dashboard(profile, semester, updates, comingSoon, data),
      if (comingSoon)
        comingSoonPage(profile, 'Courses')
      else
        coursesPage(currentSemesterCourses, approvedCourses, updates, refresh),
      if (comingSoon)
        comingSoonPage(profile, 'Curriculum')
      else
        curriculumPage(profile, curriculum, semester),
      menu(profile, updates, semester, comingSoon),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[selectedTabIndex]),
        actions: [
          IconButton(
            onPressed: () => showPlanner(data),
            tooltip: 'Study planner',
            icon: const Icon(Icons.event_note_outlined),
          ),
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
          child: pages[selectedTabIndex],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTabIndex,
        onDestinationSelected: (index) {
          setState(() => selectedTabIndex = index);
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

  void showPlanner(Record data) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => Planner(data: data)),
    );
  }

  Widget dashboard(
    Record profile,
    String? semester,
    List<Record> updates,
    bool comingSoon,
    Record data,
  ) {
    final theme = Theme.of(context);
    final upcoming = upcomingUpdates(updates, semester, DateTime.now());
    final fullName = profile['name'] as String;
    final firstName = fullName.trim().split(RegExp(r'\s+')).first;
    final department = profile['department'] as String;
    final session = profile['session'] as String;
    final registration = profile['registration'] as String;
    final semesterLabel = semester ?? 'Semester not set';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Welcome back, $firstName!',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        SummaryCard(
          icon: Icons.person_outline,
          title: fullName,
          subtitle:
              '$department · $session\n'
              'Registration: $registration\n$semesterLabel',
        ),
        FilledButton.icon(
          onPressed: () => showPlanner(data),
          icon: const Icon(Icons.event_note_outlined),
          label: const Text('Open study planner'),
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
        if (!comingSoon && semester != null) ...[
          const SectionHeading('Upcoming updates'),
          if (upcoming.isEmpty)
            const ListTile(title: Text('Nothing scheduled.')),
          for (final update in upcoming)
            UpdateTile(update: update, showCourse: true),
        ],
      ],
    );
  }

  Widget coursesPage(
    List<Record> currentSemesterCourses,
    List<Record> approvedCourses,
    List<Record> updates,
    VoidCallback refresh,
  ) {
    final availableCourses = currentSemesterCourses
        .where((course) => course['status'] != 'approved')
        .toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeading('Enrolled courses'),
        if (approvedCourses.isEmpty)
          const ListTile(
            subtitle: Text('Your approved courses will appear here.'),
          ),
        for (final course in approvedCourses)
          ListTile(
            title: Text(course['name'] as String),
            subtitle: Text('${course['code']} · ${course['semester']}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              final courseUpdates = updates
                  .where((row) => row['course_id'] == course['id'])
                  .toList();
              open(
                course['code'] as String,
                CourseUpdates(course: course, updates: courseUpdates),
              );
            },
          ),
        const Divider(),
        const SectionHeading('Running semester'),
        if (currentSemesterCourses.isEmpty)
          const ListTile(
            subtitle: Text('No courses available for enrollment.'),
          ),
        for (final course in availableCourses)
          ListTile(
            title: Text(course['name'] as String),
            subtitle: Text('${course['code']} · ${course['credits']} credits'),
            trailing: course['status'] == 'pending'
                ? const Text('Pending')
                : FilledButton.tonal(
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
    final filtered = curriculum
        .where(
          (row) =>
              matchesQuery(row, query) &&
              (status == 'All' ||
                  (row['status'] ?? 'not enrolled') == status.toLowerCase()),
        )
        .toList();
    String credits(List<Record> rows) => rows
        .fold<double>(
          0,
          (sum, r) => sum + (double.tryParse('${r['credits']}') ?? 0),
        )
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    final items = <Widget>[
      SummaryCard(
        icon: Icons.school_outlined,
        title: '${profile['department']} · ${profile['session']}',
        subtitle:
            '${filtered.length} courses · ${credits(filtered)} listed credits',
      ),
      TextFormField(
        initialValue: query,
        onChanged: (v) => setState(() => query = v),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          labelText: 'Course name or code',
        ),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final value in ['All', 'Approved', 'Pending', 'Not enrolled'])
            ChoiceChip(
              label: Text(value),
              selected: status == value,
              onSelected: (_) => setState(() => status = value),
            ),
        ],
      ),
      if (filtered.isEmpty && curriculum.isNotEmpty)
        const ListTile(title: Text('No matching courses.')),
    ];

    if (curriculum.isEmpty) {
      items.add(
        const ListTile(
          title: Text('No curriculum published for your session.'),
        ),
      );
    }

    for (final term in [...semesters, 'Electives']) {
      final termCourses = filtered
          .where((course) => course['semester'] == term)
          .toList();
      if (termCourses.isEmpty) continue;

      items.add(
        ExpansionTile(
          key: ValueKey('$term:$query:$status'),
          title: Text(term),
          subtitle: Text(
            '${termCourses.length} courses · ${credits(termCourses)} credits',
          ),
          initiallyExpanded:
              term == currentSemester || query.isNotEmpty || status != 'All',
          children: [
            for (final course in termCourses)
              ListTile(
                title: Text(course['name'] as String),
                subtitle: Text(
                  '${course['code']} · ${course['credits']} credits',
                ),
              ),
          ],
        ),
      );
    }

    return ListView(padding: const EdgeInsets.all(12), children: items);
  }

  Widget profilePage(Record profile, String? semester) {
    final profileFields = {
      'Department': profile['department'] as String,
      'Session': profile['session'] as String,
      'Current semester': semester ?? 'Semester not set',
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SummaryCard(
          icon: Icons.person_outline,
          title: profile['name'] as String,
          subtitle: 'Registration: ${profile['registration']}',
        ),
        for (final entry in profileFields.entries)
          ListTile(title: Text(entry.key), subtitle: Text(entry.value)),
      ],
    );
  }

  Widget menu(
    Record profile,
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
          onTap: () {
            final Widget routinePage;
            if (comingSoon) {
              routinePage = comingSoonPage(profile, 'Class routine');
            } else {
              routinePage = RoutineScreen(
                profile: profile,
                updates: updates,
                semester: semester,
              );
            }
            open('Class routine', routinePage);
          },
        ),
        const SectionHeading('Account'),
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text('Profile'),
          onTap: () => open('Profile', profilePage(profile, semester)),
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: const Text('Set up password recovery'),
          onTap: () => setUpRecovery(context, widget.account),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Log out'),
          onTap: widget.onLogout,
        ),
        ListTile(
          leading: const Icon(Icons.help_outline),
          title: const Text('Help & support'),
          onTap: () => showSupportDialog(context),
        ),
      ],
    );
  }
}

List<Record> upcomingUpdates(
  List<Record> updates,
  String? semester,
  DateTime now,
) {
  const scheduledKinds = {'class', 'exam', 'assignment', 'notice'};
  final scheduled = <({DateTime when, Record update})>[];
  for (final update in updates) {
    if (update['semester'] != semester ||
        !scheduledKinds.contains(update['kind'])) {
      continue;
    }
    final when = DateTime.tryParse('${update['date']}T${update['time']}');
    if (when != null && !when.isBefore(now)) {
      scheduled.add((when: when, update: update));
    }
  }
  scheduled.sort((a, b) => a.when.compareTo(b.when));
  return [for (final item in scheduled.take(5)) item.update];
}
