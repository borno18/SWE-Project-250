import 'package:flutter/material.dart';

import 'api.dart';

class ServerView extends StatefulWidget {
  const ServerView({
    super.key,
    required this.load,
    required this.builder,
    this.errorShell,
    this.refreshOnResume = false,
  });

  final Widget Function(Widget)? errorShell;
  final bool refreshOnResume;
  final Future<Record> Function() load;
  final Widget Function(Record, VoidCallback) builder;

  @override
  State<ServerView> createState() => _ServerViewState();
}

class _ServerViewState extends State<ServerView> {
  late Future<Record> result = widget.load();
  AppLifecycleListener? lifecycle;

  @override
  void initState() {
    super.initState();
    if (widget.refreshOnResume) {
      lifecycle = AppLifecycleListener(onResume: refresh);
    }
  }

  @override
  void dispose() {
    lifecycle?.dispose();
    super.dispose();
  }

  void refresh() {
    final request = widget.load();
    setState(() {
      result = request;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Record>(
      future: result,
      builder: (context, snapshot) {
        if (snapshot.hasError &&
            snapshot.connectionState == ConnectionState.done) {
          final error = snapshot.error;
          final body = Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is ApiError
                      ? error.message
                      : 'Could not load this page.',
                ),
                TextButton(onPressed: refresh, child: const Text('Try again')),
              ],
            ),
          );
          return widget.errorShell?.call(body) ?? body;
        }
        if (snapshot.hasData) return widget.builder(snapshot.data!, refresh);
        const spinner = Center(child: CircularProgressIndicator());
        return widget.errorShell?.call(spinner) ?? spinner;
      },
    );
  }
}

Future<bool> editOnServer(
  BuildContext context, {
  required String title,
  required List<Widget> children,
  required Future<Record> Function() save,
  String action = 'Save',
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => ServerForm(
          title: title,
          save: save,
          action: action,
          children: children,
        ),
      ) ??
      false;
}

class ServerForm extends StatefulWidget {
  const ServerForm({
    super.key,
    required this.title,
    required this.children,
    required this.save,
    required this.action,
  });

  final String title;
  final List<Widget> children;
  final Future<Record> Function() save;
  final String action;

  @override
  State<ServerForm> createState() => _ServerFormState();
}

class _ServerFormState extends State<ServerForm> {
  final form = GlobalKey<FormState>();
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
      await widget.save();
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (failure) {
      if (mounted) {
        setState(() {
          error = failure.message;
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: SizedBox(
          width: 420,
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...widget.children,
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: saving ? null : submit,
            child: Text(saving ? 'Saving…' : widget.action),
          ),
        ],
      ),
    );
  }
}

Widget textEntry(
  String label,
  ValueChanged<String> save, {
  String? initial,
  String? hint,
  TextInputType? keyboard,
  bool password = false,
  String? Function(String?)? validator,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    initialValue: initial,
    obscureText: password,
    autocorrect: !password,
    enableSuggestions: !password,
    keyboardType: keyboard,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
    ),
    validator:
        validator ??
        (value) => (value ?? '').trim().isEmpty ? 'Required' : null,
    onSaved: (value) => save(password ? value! : value!.trim()),
  ),
);

Widget dropdownEntry<T>(
  String label,
  Map<T, String> options, {
  T? initial,
  void Function(T?)? changed,
  void Function(T?)? saved,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<T>(
    initialValue: initial,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: [
      for (final option in options.entries)
        DropdownMenuItem(value: option.key, child: Text(option.value)),
    ],
    onChanged: changed ?? (_) {},
    onSaved: saved,
    validator: (value) => value == null ? 'Required' : null,
  ),
);

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
