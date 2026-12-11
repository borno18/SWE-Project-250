import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'degree_data.dart';
import 'server_widgets.dart';

class UpdateTile extends StatelessWidget {
  const UpdateTile({
    super.key,
    required this.update,
    this.showCourse = false,
    this.trailing,
  });

  final Record update;
  final bool showCourse;
  final Widget? trailing;

  Future<void> openLink(BuildContext context, String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // A browser may be unavailable on the device.
    }
    if (context.mounted) showMessage(context, 'Could not open the link.');
  }

  @override
  Widget build(BuildContext context) {
    final kind = update['kind'] as String;
    final url = update['url'] as String?;
    final day = kind == 'weekly'
        ? weekdays[update['weekday'] as int]
        : update['date'];
    final details = [
      if (showCourse) '${update['code']} · ${update['course_name']}',
      if (url == null)
        '${updateKinds[kind]} · $day at ${update['time']} · ${update['room']}',
      if (url != null) resourceSections[update['category']] ?? 'Resource',
    ];
    return ListTile(
      title: Text(update['title'] as String),
      subtitle: Text(details.join('\n')),
      onTap: url == null ? null : () => openLink(context, url),
      trailing:
          trailing ?? (url == null ? null : const Icon(Icons.open_in_new)),
    );
  }
}
