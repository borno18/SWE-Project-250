<p align="center">
  <img src="app/assets/classync.png" width="100" alt="Classync logo">
</p>

<h1 align="center">Classync</h1>

<p align="center">
  A shared timetable for your batch and a private study planner for your day.
</p>

<p align="center">
  <a href="https://github.com/borno18/SWE-Project-250/releases/tag/v1.1.0"><img alt="Published release 1.1.0" src="https://img.shields.io/badge/release-v1.1.0-24634b"></a>
  <a href="https://github.com/borno18/SWE-Project-250/releases/download/v1.1.0/Classync-1.1.0.apk"><img alt="Download test APK" src="https://img.shields.io/badge/download-test_APK-415f91"></a>
  <img alt="Flutter for Android" src="https://img.shields.io/badge/Flutter-Android-175d82">
</p>

<p align="center">
  <a href="#versions">Versions</a> · <a href="#run-on-android">Quick start</a> · <a href="DEMO.md">Enrollment walkthrough</a> · <a href="CHANGELOG.md">Release notes</a> · <a href="#contributing">Contributing</a>
</p>

Classync started as **SWE Project-250**. Class representatives (CRs) publish the weekly routine, review enrollment requests and post course updates. Students can check when a lab starts, open the slides and turn a deadline into a personal task.

## Versions

| Version | Status | What's included |
| --- | --- | --- |
| [**1.1.0+13**](https://github.com/borno18/SWE-Project-250/releases/tag/v1.1.0) | Released 16 December 2026 | [40 additions](CHANGELOG.md), including the study planner, searchable curriculum, roster filters and timetable undo |
| [**1.0.10+12**](https://github.com/borno18/SWE-Project-250/releases/tag/v1.0.10) | Released 12 December 2026 | CR password recovery and weekly classes in start-time order |

[Download the v1.1.0 Android APK](https://github.com/borno18/SWE-Project-250/releases/download/v1.1.0/Classync-1.1.0.apk). This debug-signed build is for direct testing and connects to the hosted API. You can also [build from source](#run-on-android) or [download v1.0.10](https://github.com/borno18/SWE-Project-250/releases/download/v1.0.10/Classync-1.0.10.apk).

## A day with the planner

<table>
  <tr>
    <td width="33%"><img src="docs/Agenda.png" alt="Agenda showing a sorting workshop, a 30-minute break and a database quiz"></td>
    <td width="33%"><img src="docs/Tasks.png" alt="Personal checklist with two of five study tasks complete"></td>
    <td width="33%"><img src="docs/Focus.png" alt="Focus timer, daily target and study time for the last seven days"></td>
  </tr>
  <tr>
    <th>Find a free slot</th>
    <th>Choose a task</th>
    <th>Track study time</th>
  </tr>
</table>

*Flutter previews of 1.1.0 with fictional course data.*

Open **Study planner** on the student dashboard. If there's a half-hour gap between a workshop and a quiz, you can use **Library** to find the slides, bookmark them and choose **Create task** from the update menu. Start a 25-minute session in **Focus**. You can switch planner tabs while the timer runs. Leaving the planner ends an unfinished session.

Personal tasks, notes, bookmarks, read status and focus history use device secure storage, separated by server and registration number. They remain after logout and don't sync across devices. Marking an assignment done is a personal reminder. It doesn't submit work. Refresh the dashboard and reopen the planner for new course updates.

## Set up a batch

1. The CR creates the batch account with a department, session and semester. Save the recovery code somewhere private.
2. The CR opens a course, generates an enrollment code and shares it with the class.
3. Students register for the same department and session, open **Courses** and request enrollment with the code.
4. The CR approves the request in **Manage course**. Students can then open **Updates** and **Resources** for that course.

SWE batches share a curriculum. Each batch has its own CR account, enrollment records and updates. Approval in one current-semester course unlocks the batch class routine. Other course materials require approval for that course. Other departments can register, but their academic sections still show **Coming soon**.

<details>
<summary>Import or export a weekly timetable</summary>

Open **Edit batch routine** on the CR dashboard. Paste a tab-separated range from a spreadsheet, using the course codes shown for the current semester.

| Day | Course code | Start time | End time | Room | Instructor (optional) |
| --- | --- | --- | --- | --- | --- |
| Sunday | SWE 211 | 09:00 | 10:30 | Lab 2 | Sam |

Use 24-hour times and full weekday names. Add missing end times to older entries. Preview the grid before publishing, since publishing replaces the semester's weekly routine. In 1.1.0 you can undo a paste or copy the validated draft back into a spreadsheet.

</details>

<details>
<summary>Recover a student or CR account</summary>

Students can generate a recovery code at signup or choose a case-sensitive code of 12 to 32 characters with at least one letter and one digit. Existing students can use **Menu → Set up password recovery**. A student reset requires the date of birth and recovery code.

CRs receive a code at signup or can choose **Set up password recovery** on the dashboard. Use **Forgot password?** with the department, session and saved code. A reset ends existing sessions for that account. Save the replacement code after any reset or CR password change.

If you're locked out without a code, [contact support](mailto:admin.classsync@gmail.com). Keep passwords and recovery codes private.

</details>

## Run on Android

For the hosted API, you only need Git, Flutter and Android tooling. This project has been tested with Flutter 3.44.8 and Dart 3.12.2. In Android Studio's SDK Manager, install Platform 36, Build-Tools 36.0.0, Platform-Tools and Command-line Tools. Enable **Show Package Details** to select the exact Build-Tools version.

```sh
git clone https://github.com/borno18/SWE-Project-250.git
cd SWE-Project-250/app
flutter doctor -v
flutter pub get --enforce-lockfile
flutter devices
flutter run
```

Start an emulator or connect an Android device with USB debugging enabled. If several devices appear, use `flutter run -d DEVICE_ID`. If Flutter reports missing Android licenses, run `flutter doctor --android-licenses` and review the prompts.

| Symptom | What to check |
| --- | --- |
| First request takes a while | The hosted service can take about a minute to wake. Check [API health](https://class-manager-borno18-api.onrender.com/health). |
| Android reports a signature mismatch | Use a fresh emulator or a build signed with the original key. Uninstalling can erase local planner data. |
| No courses appear | Check that the CR set the semester and that department and session match. |
| A new update is missing | Check enrollment approval, refresh the dashboard and reopen the relevant screen. |

### Build an Android APK

From `app/`, run `flutter build apk --release`. The output is `app/build/app/outputs/flutter-apk/app-release.apk` relative to the repository root.

By default the build uses a debug key for local testing. Before distributing an APK, configure your own keystore in the ignored file `app/android/key.properties`. Use an absolute path or a path relative to `app/android/`.

```properties
storeFile=/path/to/distribution.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=YOUR_KEY_ALIAS
keyPassword=YOUR_KEY_PASSWORD
```

Keep the keystore and passwords outside version control. Android requires the same signing identity for in-place updates.

## Run the API locally

```mermaid
flowchart LR
    A[Flutter app] -->|HTTPS + JSON| B[Flask API]
    B -->|SQL via psycopg| C[(Supabase PostgreSQL)]
    A -->|Personal planner| D[Device secure storage]
```

The [Flutter client](app/lib/) sends a bearer token with authenticated requests. The [Flask API](server/server.py) checks session, role and batch access. Only the server needs database credentials.

1. Create a development database. Apply **all** [SQL migrations](server/supabase/migrations/) in filename order. On plain PostgreSQL, create the roles `anon` and `authenticated` first if they're missing.
2. Give a separate PostgreSQL login membership in `class_manager_backend`. Set `CLASS_MANAGER_DATABASE_URL` in the server shell or put the [connection string](https://supabase.com/docs/guides/database/connecting-to-postgres) in the ignored file `server/.database-url`.
3. From the repository root, start the server in PowerShell.

```powershell
Set-Location server
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe server.py
```

In a second terminal, run the app from `app/` against the standard Android emulator's host address.

```sh
flutter run --dart-define=CLASS_MANAGER_API=http://10.0.2.2:8080
```

Release builds require HTTPS. Apply migrations before deploying an API version that needs them. The 1.1.0 planner requires no new database migration.

## Contributing

Use fictional student information in tests and screenshots. Keep credentials, recovery codes, real enrollment records and signing files out of issues and pull requests. Send sensitive reports to [Classync support](mailto:admin.classsync@gmail.com).

Run the Flutter checks from `app/`.

```sh
flutter analyze
flutter test
```

To regenerate the README images, run `flutter test test/screenshots.dart` from `app/`. For the API suite, point `CLASS_MANAGER_TEST_DATABASE_URL` at an isolated, migrated database and run `.\.venv\Scripts\python.exe -m unittest -v` from `server/`. The suite skips database tests when the variable is missing.

For a project presentation, see the [demo](DEMO.md), [বাংলা রিপোজিটরি গাইড](docs/Classync-repository-guide-bn.md) and [ভাইভা প্রশ্ন](docs/Classync-viva-questions-bn.md).
