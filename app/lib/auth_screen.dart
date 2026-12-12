import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'degree_data.dart';
import 'server_widgets.dart';
import 'support_note.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.api, required this.onLogin});

  final Api api;
  final ValueChanged<Account> onLogin;

  Future<void> openLogin(BuildContext context, bool isCr) async {
    final account = await Navigator.of(context).push<Account>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(api: api, cr: isCr),
      ),
    );
    if (account != null && context.mounted) onLogin(account);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      bottomNavigationBar: const SupportNote(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              shrinkWrap: true,
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/classync.png',
                      width: 72,
                      height: 72,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(
                    'Classync',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Welcome! Sign in to find your courses, class updates, and resources.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () => openLogin(context, false),
                  icon: const Icon(Icons.school_outlined),
                  label: const Text('Student login'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () => openLogin(context, true),
                  icon: const Icon(Icons.admin_panel_settings_outlined),
                  label: const Text('CR login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.api,
    this.cr = false,
    this.signup = false,
  });

  final Api api;
  final bool cr;
  final bool signup;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final form = GlobalKey<FormState>();
  final fields = <String, dynamic>{};
  bool saving = false;
  String? error;

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();

    setState(() {
      error = null;
      saving = true;
    });
    try {
      final String endpoint;
      if (widget.cr && widget.signup) {
        endpoint = '/signup/cr';
      } else if (widget.cr) {
        endpoint = '/login/cr';
      } else if (widget.signup) {
        endpoint = '/signup';
      } else {
        endpoint = '/login/student';
      }

      final data = await widget.api.send(
        endpoint,
        method: 'POST',
        fields: fields,
      );
      if (!mounted) return;
      final token = data['token'] as String;
      final role = data['role'] as String;
      Navigator.pop(context, Account(widget.api, token, role));
    } on ApiError catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> openSignup() async {
    final account = await Navigator.of(context).push<Account>(
      MaterialPageRoute(
        builder: (_) =>
            LoginScreen(api: widget.api, cr: widget.cr, signup: true),
      ),
    );
    if (account != null && mounted) Navigator.pop(context, account);
  }

  String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    final validPattern = RegExp(r'^\p{L}+( \p{L}+)*$', unicode: true);
    if (validPattern.hasMatch(trimmed)) {
      return null;
    }
    return 'Use letters and single spaces.';
  }

  String? validatePassword(String? value) {
    final length = value?.length ?? 0;
    if (widget.signup && length < 8) {
      return 'Use at least 8 characters.';
    }
    if (value == null || value.trim().isEmpty || length > 128) {
      return 'Enter a password of up to 128 characters.';
    }
    return null;
  }

  Widget input(
    String label,
    String key, {
    String? hint,
    String? Function(String?)? validator,
    List<TextInputFormatter>? formatters,
    TextInputType? keyboard,
  }) {
    final isPassword = key == 'password';
    final effectiveValidator =
        validator ??
        (value) {
          if ((value ?? '').trim().isEmpty) return 'Required';
          return null;
        };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        decoration: InputDecoration(labelText: label, hintText: hint),
        keyboardType: keyboard,
        inputFormatters: formatters,
        obscureText: isPassword,
        autocorrect: !isPassword,
        enableSuggestions: !isPassword,
        textInputAction: isPassword
            ? TextInputAction.done
            : TextInputAction.next,
        onFieldSubmitted: isPassword
            ? (_) {
                if (!saving) submit();
              }
            : null,
        validator: effectiveValidator,
        onSaved: (value) {
          if (isPassword) {
            fields[key] = value;
          } else {
            fields[key] = value!.trim();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String title;
    if (widget.signup && widget.cr) {
      title = 'Create CR account';
    } else if (widget.signup) {
      title = 'Create student account';
    } else if (widget.cr) {
      title = 'CR login';
    } else {
      title = 'Student login';
    }

    final departmentOptions = {
      for (final department in departments) department: department,
    };
    final semesterOptions = {for (final term in semesters) term: term};

    final String submitLabel;
    if (saving) {
      submitLabel = 'Please wait…';
    } else if (widget.signup) {
      submitLabel = 'Create account';
    } else {
      submitLabel = 'Log in';
    }

    return Scaffold(
      bottomNavigationBar: const SupportNote(),
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (widget.signup && !widget.cr)
                    input(
                      'Name',
                      'name',
                      hint: 'Letters and spaces only',
                      formatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[\p{L} ]', unicode: true),
                        ),
                        LengthLimitingTextInputFormatter(80),
                      ],
                      validator: validateName,
                    ),
                  if (!widget.cr)
                    input(
                      'Registration number',
                      'registration',
                      hint: 'Digits only',
                      formatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(24),
                      ],
                      keyboard: TextInputType.number,
                    ),
                  if (widget.signup || widget.cr) ...[
                    if (widget.cr && widget.signup)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'One CR account per department and session.',
                        ),
                      ),
                    dropdownEntry(
                      'Department',
                      departmentOptions,
                      saved: (value) => fields['department'] = value,
                    ),
                    input(
                      'Session (2022-23 format)',
                      'session',
                      hint: '2022-23',
                      validator: (value) {
                        if (validSession(value)) return null;
                        return 'Use consecutive years like 2022-23.';
                      },
                    ),
                    if (widget.cr && widget.signup)
                      dropdownEntry(
                        'Current semester',
                        semesterOptions,
                        saved: (value) => fields['semester'] = value,
                      ),
                  ],
                  input(
                    'Password',
                    'password',
                    hint: widget.signup ? '8 to 128 characters' : null,
                    validator: validatePassword,
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: saving ? null : submit,
                    child: Text(submitLabel),
                  ),
                  if (!widget.signup)
                    Center(
                      child: TextButton(
                        onPressed: saving ? null : openSignup,
                        child: const Text('Create new account'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
