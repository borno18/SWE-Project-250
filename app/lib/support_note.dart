import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'server_widgets.dart';

const supportEmail = 'admin.classsync@gmail.com';

Future<void> showSupportDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Help & support'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('For help with your account or class, email us at'),
            SizedBox(height: 8),
            SelectableText(supportEmail),
          ],
        ),
      ),
      actions: [
        FilledButton.tonal(
          onPressed: () async {
            await Clipboard.setData(const ClipboardData(text: supportEmail));
            if (dialogContext.mounted) {
              showMessage(dialogContext, 'Support email copied.');
            }
          },
          child: const Text('Copy email'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
