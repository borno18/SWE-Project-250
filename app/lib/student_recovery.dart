import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'server_widgets.dart';

Widget birthDateEntry(ValueChanged<String> save) {
  return textEntry(
    'Date of birth',
    save,
    hint: 'YYYY-MM-DD',
    keyboard: TextInputType.datetime,
    validator: (value) {
      final text = value?.trim() ?? '';
      final day = DateTime.tryParse(text);
      if (day == null ||
          text != day.toIso8601String().split('T').first ||
          !day.isBefore(DateUtils.dateOnly(DateTime.now()))) {
        return 'Enter a past date in YYYY-MM-DD format.';
      }
      return null;
    },
  );
}

Widget recoveryCodeChoice(
  Record fields, {
  String key = 'recovery_code',
  String label = 'Choose a recovery code',
}) {
  return PasswordEntry(
    label: label,
    hint: '12–32 letters and numbers',
    secretName: 'recovery code',
    validator: (value) {
      final code = value ?? '';
      if (code.isEmpty) return null;
      if (!RegExp(r'^[A-Za-z0-9]{12,32}$').hasMatch(code) ||
          !RegExp(r'[A-Za-z]').hasMatch(code) ||
          !RegExp(r'[0-9]').hasMatch(code)) {
        return 'Use 12 to 32 letters and numbers, with no spaces.';
      }
      return null;
    },
    onSaved: (value) {
      if (value == null || value.isEmpty) {
        fields.remove(key);
      } else {
        fields[key] = value;
      }
    },
  );
}

const recoveryCodeHint = Text(
  'Choose a private code with both letters and numbers, or leave it blank for Classync to generate one.',
);

Future<void> showRecoveryCode(BuildContext context, String code) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('Save your recovery code'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Keep this code somewhere private. You’ll need it with your date of birth to reset your password.',
          ),
          const SizedBox(height: 12),
          SelectableText(code),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            if (dialogContext.mounted) {
              showMessage(dialogContext, 'Recovery code copied.');
            }
          },
          child: const Text('Copy code'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

Future<void> setUpRecovery(BuildContext context, Account account) async {
  final fields = <String, dynamic>{};
  String? code;
  final saved = await editOnServer(
    context,
    title: 'Set up password recovery',
    children: [
      recoveryCodeHint,
      const SizedBox(height: 12),
      birthDateEntry((value) => fields['birth_date'] = value),
      recoveryCodeChoice(fields),
      textEntry(
        'Current password',
        (value) => fields['current_password'] = value,
        password: true,
      ),
    ],
    save: () async {
      final result = await account.post('/student/recovery', fields);
      code = result['recovery_code'] as String?;
      return result;
    },
  );
  if (!saved || !context.mounted) return;
  if (code != null) {
    await showRecoveryCode(context, code!);
  } else {
    showMessage(context, 'Your recovery code is set.');
  }
}

Future<void> resetStudentPassword(BuildContext context, Api api) async {
  final fields = <String, dynamic>{};
  String? code;
  final saved = await editOnServer(
    context,
    title: 'Reset student password',
    action: 'Reset password',
    children: [
      const Text(
        'Use the recovery code you saved. If you haven’t set up recovery, contact support.',
      ),
      const SizedBox(height: 12),
      textEntry(
        'Registration number',
        (value) => fields['registration'] = value,
        keyboard: TextInputType.number,
      ),
      birthDateEntry((value) => fields['birth_date'] = value),
      textEntry(
        'Recovery code',
        (value) => fields['recovery_code'] = value,
        password: true,
      ),
      recoveryCodeChoice(
        fields,
        key: 'new_recovery_code',
        label: 'New recovery code (optional)',
      ),
      textEntry(
        'New password',
        (value) => fields['new_password'] = value,
        password: true,
        validator: validateNewPassword,
      ),
    ],
    save: () async {
      final result = await api.send(
        '/student/reset-password',
        method: 'POST',
        fields: fields,
      );
      code = result['recovery_code'] as String?;
      return result;
    },
  );
  if (!saved || !context.mounted) return;
  if (code != null) await showRecoveryCode(context, code!);
  if (context.mounted) {
    showMessage(context, 'Password reset. Log in with your new password.');
  }
}

String? validateNewPassword(String? value) {
  if (value == null ||
      value.trim().isEmpty ||
      value.length < 8 ||
      value.length > 128) {
    return 'Enter a password of 8 to 128 characters.';
  }
  return null;
}
