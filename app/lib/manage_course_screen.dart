import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'server_widgets.dart';
import 'update_tile.dart';

class ManageCourseScreen extends StatefulWidget {
  const ManageCourseScreen({
    super.key,
    required this.account,
    required this.id,
  });

  final Account account;
  final int id;

  @override
  State<ManageCourseScreen> createState() => _ManageCourseScreenState();
}

class _ManageCourseScreenState extends State<ManageCourseScreen> {
  String get coursePath => '/cr/courses/${widget.id}';
  bool working = false;

  Future<void> action(
    Future<Record> Function() request,
    VoidCallback refresh,
  ) async {
    setState(() => working = true);
    try {
      await request();
      if (mounted) refresh();
    } on ApiError catch (error) {
      if (mounted) {
        showMessage(context, error.message);
        refresh();
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> publish(
    VoidCallback refresh, {
    Record? update,
    bool weeklyOnly = false,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateEditor(
        account: widget.account,
        path: '$coursePath/updates',
        update: update,
        weeklyOnly: weeklyOnly,
      ),
    );
    if (saved == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage course')),
      body: ServerView(
        load: () => widget.account.get(coursePath),
        builder: (data, refresh) {
          final course = data['course'] as Record;
          final enrollmentCode = course['enrollment_code'] as String?;
          final members = records(data, 'members');
          final updates = records(data, 'updates');
          final weeklyClasses =
              updates.where((update) => update['kind'] == 'weekly').toList()
                ..sort((a, b) {
                  final dayOrder = (a['weekday'] as int).compareTo(
                    b['weekday'] as int,
                  );
                  if (dayOrder != 0) return dayOrder;
                  return (a['time'] as String).compareTo(b['time'] as String);
                });
          final pendingMembers = members
              .where((member) => member['status'] == 'pending')
              .toList();
          final approvedMembers = members
              .where((member) => member['status'] == 'approved')
              .toList();

          final String codeSubtitle;
          if (enrollmentCode == null) {
            codeSubtitle = 'Generate a code to open enrollment.';
          } else {
            codeSubtitle = enrollmentCode;
          }

          Widget? copyButton;
          if (enrollmentCode != null) {
            copyButton = IconButton(
              tooltip: 'Copy enrollment code',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: enrollmentCode));
                if (context.mounted) {
                  showMessage(context, 'Enrollment code copied.');
                }
              },
              icon: const Icon(Icons.copy),
            );
          }

          final String codeButtonLabel;
          if (enrollmentCode == null) {
            codeButtonLabel = 'Generate code';
          } else {
            codeButtonLabel = 'Replace enrollment code';
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SummaryCard(
                icon: Icons.menu_book_outlined,
                title: course['name'] as String,
                subtitle: '${course['code']} · ${course['semester']}',
              ),
              ListTile(
                title: const Text('Enrollment code'),
                subtitle: SelectableText(codeSubtitle),
                trailing: copyButton,
              ),
              OutlinedButton(
                onPressed: working
                    ? null
                    : () => action(
                        () => widget.account.post('$coursePath/code'),
                        refresh,
                      ),
                child: Text(codeButtonLabel),
              ),
              const Divider(),
              ListTile(
                title: const Text('Members'),
                trailing: IconButton(
                  tooltip: 'Refresh members',
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ),
              if (pendingMembers.isEmpty)
                const ListTile(
                  subtitle: Text('No pending enrollment requests.'),
                ),
              for (final member in pendingMembers)
                ListTile(
                  title: Text(member['name'] as String),
                  subtitle: Text('${member['registration']} · Pending'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Approve request',
                        icon: const Icon(Icons.check),
                        onPressed: working
                            ? null
                            : () => decide(member, 'approve', refresh),
                      ),
                      IconButton(
                        tooltip: 'Decline request',
                        icon: const Icon(Icons.close),
                        onPressed: working
                            ? null
                            : () => decide(member, 'decline', refresh),
                      ),
                    ],
                  ),
                ),
              for (final member in approvedMembers)
                ListTile(
                  title: Text(member['name'] as String),
                  subtitle: Text('${member['registration']} · Enrolled'),
                ),
              const Divider(),
              const SectionHeading('Class routine'),
              if (weeklyClasses.isEmpty)
                const ListTile(title: Text('No weekly classes scheduled.')),
              OutlinedButton.icon(
                onPressed: working
                    ? null
                    : () => publish(refresh, weeklyOnly: true),
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Add weekly class'),
              ),
              for (final update in weeklyClasses)
                editableUpdate(update, refresh, weeklyOnly: true),
              const Divider(),
              FilledButton.icon(
                onPressed: working ? null : () => publish(refresh),
                icon: const Icon(Icons.add),
                label: const Text('Publish course update'),
              ),
              for (final update in updates)
                if (update['kind'] != 'weekly') editableUpdate(update, refresh),
            ],
          );
        },
      ),
    );
  }

  Widget editableUpdate(
    Record update,
    VoidCallback refresh, {
    bool weeklyOnly = false,
  }) {
    return UpdateTile(
      update: update,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: weeklyOnly ? 'Edit weekly class' : 'Edit update',
            icon: const Icon(Icons.edit_outlined),
            onPressed: working
                ? null
                : () =>
                      publish(refresh, update: update, weeklyOnly: weeklyOnly),
          ),
          IconButton(
            tooltip: weeklyOnly ? 'Delete weekly class' : 'Delete update',
            icon: const Icon(Icons.delete_outline),
            onPressed: working ? null : () => deleteUpdate(update, refresh),
          ),
        ],
      ),
    );
  }

  void decide(Record member, String decision, VoidCallback refresh) {
    final registration = member['registration'];
    action(
      () => widget.account.post('$coursePath/members/$registration', {
        'action': decision,
      }),
      refresh,
    );
  }

  Future<void> deleteUpdate(Record update, VoidCallback refresh) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this update?'),
        content: Text(update['title'] as String),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final updateId = update['id'];
      await action(
        () => widget.account.delete('$coursePath/updates/$updateId'),
        refresh,
      );
    }
  }
}

class UpdateEditor extends StatefulWidget {
  const UpdateEditor({
    super.key,
    required this.account,
    required this.path,
    this.update,
    this.weeklyOnly = false,
  });

  final Account account;
  final String path;
  final Record? update;
  final bool weeklyOnly;

  @override
  State<UpdateEditor> createState() => _UpdateEditorState();
}

class _UpdateEditorState extends State<UpdateEditor> {
  late String kind =
      widget.update?['kind'] as String? ??
      (widget.weeklyOnly ? 'weekly' : 'class');
  final data = <String, dynamic>{};

  @override
  Widget build(BuildContext context) {
    final existingUpdate = widget.update;
    final String title;
    final String actionLabel;
    final String savePath;
    if (existingUpdate == null) {
      title = widget.weeklyOnly ? 'Add weekly class' : 'Publish course update';
      actionLabel = widget.weeklyOnly ? 'Save' : 'Publish';
      savePath = widget.path;
    } else {
      title = widget.weeklyOnly ? 'Edit weekly class' : 'Edit course update';
      actionLabel = 'Save';
      savePath = '${widget.path}/${existingUpdate['id']}';
    }

    final formFields = <Widget>[
      if (!widget.weeklyOnly)
        dropdownEntry(
          'Type',
          updateKinds,
          initial: kind,
          changed: (value) => setState(() => kind = value!),
        ),
      textEntry(
        'Title or topic',
        (value) => data['title'] = value,
        initial: existingUpdate?['title'] as String?,
      ),
    ];

    if (kind == 'resource') {
      formFields.addAll([
        dropdownEntry(
          'Resource section',
          resourceSections,
          initial: existingUpdate?['category'] as String? ?? 'teacher',
          saved: (value) => data['category'] = value,
        ),
        textEntry(
          'Web address',
          (value) => data['url'] = value,
          hint: 'https://',
          initial: existingUpdate?['url'] as String?,
          keyboard: TextInputType.url,
        ),
      ]);
    } else {
      if (kind == 'weekly') {
        formFields.add(
          dropdownEntry(
            'Day',
            weekdays.asMap(),
            initial: existingUpdate?['weekday'] as int? ?? 0,
            saved: (value) => data['weekday'] = value,
          ),
        );
      } else {
        final dateLabel = kind == 'assignment' ? 'Deadline date' : 'Date';
        formFields.add(
          textEntry(
            dateLabel,
            (value) => data['date'] = value,
            hint: 'YYYY-MM-DD',
            initial: existingUpdate?['date'] as String?,
            keyboard: TextInputType.datetime,
          ),
        );
      }

      final timeLabel = kind == 'assignment' ? 'Deadline time' : 'Time';
      formFields.addAll([
        textEntry(
          timeLabel,
          (value) => data['time'] = value,
          hint: 'HH:MM (24 hour)',
          initial: existingUpdate?['time'] as String?,
          keyboard: TextInputType.datetime,
        ),
        if (kind != 'notice')
          textEntry(
            'Room, venue, or submission location',
            (value) => data['room'] = value,
            initial: existingUpdate?['room'] as String?,
          ),
      ]);
    }

    return ServerForm(
      title: title,
      action: actionLabel,
      save: () => widget.account.post(savePath, {...data, 'kind': kind}),
      children: formFields,
    );
  }
}
