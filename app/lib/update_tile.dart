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

    final title = update['title'] as String;
    if (url != null) {
      final host = Uri.tryParse(url)?.host ?? '';
      final isDrive = host == 'drive.google.com' || host == 'docs.google.com';
      final linkLabel = isDrive ? 'Open in Google Drive' : 'Open resource';
      final tile = ListTile(
        leading: CircleAvatar(
          child: Icon(isDrive ? Icons.folder_open : Icons.link),
        ),
        title: Text(title),
        subtitle: Text(host.isEmpty ? linkLabel : '$linkLabel · $host'),
        onTap: () => openLink(context, url),
        trailing: trailing ?? const Icon(Icons.open_in_new),
      );
      return Card.filled(clipBehavior: Clip.antiAlias, child: tile);
    }

    final theme = Theme.of(context);
    final (icon, color) = switch (kind) {
      'exam' => (Icons.quiz_outlined, Colors.red),
      'assignment' => (Icons.assignment_outlined, Colors.orange),
      'class' => (Icons.event_outlined, Colors.blue),
      'weekly' => (Icons.calendar_today_outlined, Colors.teal),
      'notice' => (Icons.campaign_outlined, Colors.purple),
      _ => (Icons.notifications_none, Colors.blueGrey),
    };
    final dark = theme.brightness == Brightness.dark;
    final foreground = dark
        ? color.shade100
        : Color.lerp(color.shade900, Colors.black, 0.28)!;
    final background = Color.alphaBlend(
      color.shade400.withValues(alpha: dark ? 0.18 : 0.13),
      theme.colorScheme.surface,
    );
    final kindLabel = updateKinds[kind] ?? 'Update';

    final Object? day;
    if (kind == 'weekly') {
      day = weekdays[update['weekday'] as int];
    } else {
      day = update['date'];
    }
    final endTime = update['end_time'] as String?;
    final String time;
    if (endTime == null) {
      time = '${update['time']}';
    } else {
      time = '${update['time']}–$endTime';
    }
    final instructor = update['instructor'] as String?;
    final room = update['room'] as String?;
    final location = [
      if (instructor != null && instructor.isNotEmpty) instructor,
      if (room != null && room.isNotEmpty)
        if (int.tryParse(room) != null) 'Room $room' else room,
    ];
    final schedule = '$day at $time';
    final genericTitle = title.trim().toLowerCase() == kindLabel.toLowerCase();
    final details = [
      if (showCourse) '${update['code']} · ${update['course_name']}',
      if (!genericTitle) schedule,
      if (location.isNotEmpty) location.join(' · '),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16, color: foreground),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          kindLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 8),
            Text(
              genericTitle ? schedule : title,
              style: theme.textTheme.titleMedium,
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                details.join('\n'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
