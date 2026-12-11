import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'app_theme.dart';
import 'degree_data.dart';
import 'server_widgets.dart';
import 'update_tile.dart';
import 'support_note.dart';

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
  String get path => '/cr/courses/${widget.id}';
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

  Future<void> publish(VoidCallback refresh, [Record? update]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateEditor(
        account: widget.account,
        path: '$path/updates',
        update: update,
      ),
    );
    if (saved == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SupportNote(),
      appBar: AppBar(title: const Text('Manage course')),
      body: ServerView(
        load: () => widget.account.get(path),
        builder: (data, refresh) {
          final course = data['course'] as Record;
          final code = course['enrollment_code'] as String?;
          final members = records(data, 'members');
          final pending = members.where(
            (member) => member['status'] == 'pending',
          );
          final approved = members.where(
            (member) => member['status'] == 'approved',
          );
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
                subtitle: SelectableText(
                  code ?? 'Generate a code to open enrollment.',
                ),
                trailing: code == null
                    ? null
                    : IconButton(
                        tooltip: 'Copy enrollment code',
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: code));
                          if (context.mounted) {
                            showMessage(context, 'Enrollment code copied.');
                          }
                        },
                        icon: const Icon(Icons.copy),
                      ),
              ),
              OutlinedButton(
                onPressed: working
                    ? null
                    : () => action(
                        () => widget.account.post('$path/code'),
                        refresh,
                      ),
                child: Text(
                  code == null ? 'Generate code' : 'Replace enrollment code',
                ),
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
              if (pending.isEmpty)
                const ListTile(
                  subtitle: Text('No pending enrollment requests.'),
                ),
              for (final member in pending)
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
              for (final member in approved)
                ListTile(
                  title: Text(member['name'] as String),
                  subtitle: Text('${member['registration']} · Enrolled'),
                ),
              const Divider(),
              FilledButton.icon(
                onPressed: working ? null : () => publish(refresh),
                icon: const Icon(Icons.add),
                label: const Text('Publish course update'),
              ),
              for (final update in records(data, 'updates'))
                UpdateTile(
                  update: update,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit update',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: working
                            ? null
                            : () => publish(refresh, update),
                      ),
                      IconButton(
                        tooltip: 'Delete update',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: working
                            ? null
                            : () => deleteUpdate(update, refresh),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void decide(Record member, String decision, VoidCallback refresh) {
    action(
      () => widget.account.post('$path/members/${member['registration']}', {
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
      await action(
        () => widget.account.delete('$path/updates/${update['id']}'),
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
  });

  final Account account;
  final String path;
  final Record? update;

  @override
  State<UpdateEditor> createState() => _UpdateEditorState();
}

class _UpdateEditorState extends State<UpdateEditor> {
  late String kind = widget.update?['kind'] as String? ?? 'class';
  final data = <String, dynamic>{};

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    return ServerForm(
      title: update == null ? 'Publish course update' : 'Edit course update',
      action: update == null ? 'Publish' : 'Save',
      save: () => widget.account.post(
        update == null ? widget.path : '${widget.path}/${update['id']}',
        {...data, 'kind': kind},
      ),
      children: [
        dropdownEntry(
          'Type',
          updateKinds,
          initial: kind,
          changed: (value) => setState(() => kind = value!),
        ),
        textEntry(
          'Title or topic',
          (value) => data['title'] = value,
          initial: update?['title'] as String?,
        ),
        if (kind == 'resource') ...[
          dropdownEntry(
            'Resource section',
            resourceSections,
            initial: update?['category'] as String? ?? 'teacher',
            saved: (value) => data['category'] = value,
          ),
          textEntry(
            'Web address',
            (value) => data['url'] = value,
            hint: 'https://',
            initial: update?['url'] as String?,
            keyboard: TextInputType.url,
          ),
        ] else ...[
          if (kind == 'weekly')
            dropdownEntry(
              'Day',
              weekdays.asMap(),
              initial: update?['weekday'] as int? ?? 0,
              saved: (value) => data['weekday'] = value,
            )
          else
            textEntry(
              kind == 'assignment' ? 'Deadline date' : 'Date',
              (value) => data['date'] = value,
              hint: 'YYYY-MM-DD',
              initial: update?['date'] as String?,
              keyboard: TextInputType.datetime,
            ),
          textEntry(
            kind == 'assignment' ? 'Deadline time' : 'Time',
            (value) => data['time'] = value,
            hint: 'HH:MM (24 hour)',
            initial: update?['time'] as String?,
            keyboard: TextInputType.datetime,
          ),
          textEntry(
            'Room, venue, or submission location',
            (value) => data['room'] = value,
            initial: update?['room'] as String?,
          ),
        ],
      ],
    );
  }
}
