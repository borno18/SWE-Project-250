import 'dart:convert';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_theme.dart';
import 'auth_screen.dart';
import 'cr_dashboard.dart';
import 'student_screen.dart';
import 'support_note.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(ClassManager(preferences: preferences));
}

class ClassManager extends StatefulWidget {
  const ClassManager({super.key, required this.preferences, this.api});

  final SharedPreferences preferences;
  final Api? api;

  @override
  State<ClassManager> createState() => _ClassManagerState();
}

class _ClassManagerState extends State<ClassManager> {
  static const storage = FlutterSecureStorage();
  late final api = widget.api ?? Api();
  late final sessionKey =
      'classManager.session.${base64Url.encode(utf8.encode(Api.baseUrl))}';
  late bool darkMode = widget.preferences.getBool('classManager.dark') ?? false;
  Account? account;
  bool restoring = true;
  String? restoreError;

  @override
  void initState() {
    super.initState();
    restoreLogin();
  }

  Future<void> restoreLogin() async {
    setState(() {
      restoring = true;
      restoreError = null;
    });
    try {
      final token = await storage.read(key: sessionKey);
      if (token == null) return;
      final result = await api.send('/session', token: token);
      final role = result['role'] as String;
      if (mounted) account = Account(api, token, role);
    } on ApiError catch (error) {
      if (error.status == 401) {
        await clearSavedLogin();
      } else if (mounted) {
        restoreError = error.message;
      }
    } on Exception {
      // Sign-in still works when secure storage is unavailable.
    } finally {
      if (mounted) setState(() => restoring = false);
    }
  }

  Future<void> saveLogin(Account active) async {
    try {
      await storage.write(key: sessionKey, value: active.token);
    } on Exception {
      // Keep the sign-in in memory for this run.
    }
    if (mounted) setState(() => account = active);
  }

  Future<void> clearSavedLogin() async {
    try {
      await storage.delete(key: sessionKey);
    } on Exception {
      // The server session can still be revoked.
    }
  }

  Future<void> logout() async {
    final oldAccount = account;
    await clearSavedLogin();
    if (mounted) setState(() => account = null);
    try {
      await oldAccount?.post('/logout');
    } on ApiError {
      // The local sign-in ends even if the server is unreachable.
    }
  }

  void changeTheme(bool value) {
    setState(() => darkMode = value);
    widget.preferences.setBool('classManager.dark', value);
  }

  @override
  void dispose() {
    if (widget.api == null) api.client.close();
    super.dispose();
  }

  Widget activeScreen() {
    if (restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final failure = restoreError;
    if (failure != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Classync')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(failure),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: restoreLogin,
                child: const Text('Try again'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: () async {
                  await clearSavedLogin();
                  if (mounted) setState(() => restoreError = null);
                },
                child: const Text('Use another account'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: () => showSupportDialog(context),
                child: const Text('Contact support'),
              ),
            ],
          ),
        ),
      );
    }
    final activeAccount = account;
    if (activeAccount == null) {
      return WelcomeScreen(api: api, onLogin: saveLogin);
    }
    if (activeAccount.role == 'cr') {
      return CrDashboard(account: activeAccount, onLogout: logout);
    }
    return StudentScreen(
      account: activeAccount,
      darkMode: darkMode,
      onThemeChanged: changeTheme,
      onLogout: logout,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (light, dark) => MaterialApp(
        title: 'Classync',
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light, light),
        darkTheme: appTheme(Brightness.dark, dark),
        themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
        home: activeScreen(),
      ),
    );
  }
}
