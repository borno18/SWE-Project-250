import 'package:flutter/material.dart';

class SupportNote extends StatelessWidget {
  const SupportNote({super.key, this.padBottom = true});

  final bool padBottom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      bottom: padBottom,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: SelectableText(
          'For any questions, contact admin.classsync@gmail.com',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
