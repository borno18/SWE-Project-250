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
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    } catch (_) {
      // A browser may be unavailable on the device.
    }
    if (context.mounted) showMessage(context, 'Could not open the link.');
  }

  @override
  Widget build(BuildContext context) {
    final kind = update['kind'] as String;
    final url = update['url'] as String?;

    final Object? scheduleDay;
    if (kind == 'weekly') {
      scheduleDay = weekdays[update['weekday'] as int];
    } else {
      scheduleDay = update['date'];
    }

    final details = <String>[];
    if (showCourse) {
      details.add('${update['code']} · ${update['course_name']}');
    }
    if (url == null) {
      final kindLabel = updateKinds[kind];
      final time = update['time'];
      final room = update['room'];
      details.add('$kindLabel · $scheduleDay at $time · $room');
    } else {
      final category = update['category'];
      details.add(resourceSections[category] ?? 'Resource');
    }

    final VoidCallback? onTap;
    if (url != null) {
      onTap = () => openLink(context, url);
    } else {
      onTap = null;
    }

    Widget? trailingWidget = trailing;
    if (trailingWidget == null && url != null) {
      trailingWidget = const Icon(Icons.open_in_new);
    }

    return ListTile(
      title: Text(update['title'] as String),
      subtitle: Text(details.join('\n')),
      onTap: onTap,
      trailing: trailingWidget,
    );
  }
}
