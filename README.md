# SWE Project-250 | Classync

Classync is a Flutter application for course enrollment and batch coordination. Students can find their semester's courses, request enrollment, and view class updates. Class representatives manage enrollment requests, schedules, and resources for their own batch.

## Features

| Student | Class representative (CR) |
| --- | --- |
| View available courses, the degree curriculum, and the class routine. | Set the current semester and generate course enrollment codes. |
| Submit an enrollment request with a course code and check its status. | Approve or decline enrollment requests. |
| Open approved courses to view classes, exams, assignments, notices, and resource links. | Publish and manage classes, schedules, assignments, notices, and resource links. |

SWE batches share a degree curriculum. Each batch has its own course enrollments, announcements, and CR account. Students from other departments can register and see a **Coming soon** message in their academic sections.

The dashboard shows the next five dated updates for the current semester. Each enrolled course has Updates and Resources tabs with its full history.

CRs receive a private recovery code at signup. Existing CRs can sign in and select **Set up password recovery** on the dashboard. To reset a forgotten password, select **Forgot password?** on the CR login screen and enter the department, session, and saved code. A reset ends all CR sessions for that batch. Save the replacement code after every password change or reset. If you are locked out without a code, contact support. Never share your password or recovery code.

New students can choose a recovery code at signup or have Classync generate one. A chosen code is case-sensitive and uses 12 to 32 characters, with at least one letter and one digit. Existing students can set one up from **Menu → Set up password recovery** after signing in. A password reset requires the date of birth and the recovery code. It replaces the code and ends the student's existing sessions.

CRs can open **Edit batch routine** from the CR dashboard to draft the current semester's weekly timetable. Add classes by day or paste spreadsheet rows with Day, Course code, Start time, End time, Room, and optional Instructor. Use 24-hour times. Preview the grid before publishing the whole routine. Older weekly entries with only a start time need an end time before they can be republished.

## Architecture

```text
Flutter app ── HTTPS / JSON ── Flask API ── PostgreSQL ── Supabase
```

The [Flutter app](app/) handles screens and input. The [Flask API](server/server.py) validates sessions and checks batch permissions. [Supabase PostgreSQL](server/supabase/migrations/) stores the curriculum, accounts, enrollments, and updates.

For a project presentation, use the [demo walkthrough](DEMO.md) to trace an enrollment request from the student screen to CR approval.

## Run the Android app

Install Flutter 3.44 and the Android SDK. Connect a device or start an emulator, then run these commands from the repository root.

```sh
cd app
flutter pub get
flutter devices
flutter run
```

Use the [API status endpoint](https://class-manager-borno18-api.onrender.com/health) to check the hosted service. It may take about a minute to wake after being idle. [Render free plan](https://render.com/docs/free#spinning-down-on-idle)

To build the release APK, run this command from `app/`.

```sh
flutter build apk --release
```

The APK is written to `app/build/app/outputs/flutter-apk/app-release.apk` relative to the repository root.

## Run the API locally

Apply the [database migration](server/supabase/migrations/) to a Supabase development database. Configure a PostgreSQL login with membership in `class_manager_backend`, then set `CLASS_MANAGER_DATABASE_URL` in the shell that runs the server. The server can also read the connection string from a local `server/.database-url` file. [Supabase connection guide](https://supabase.com/docs/guides/database/connecting-to-postgres)

Run these commands in PowerShell from the repository root.

```powershell
Set-Location server
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe server.py
```

Both debug and release builds use the hosted HTTPS API by default. To use a local server on port 8080 from the standard Android emulator, run `flutter run --dart-define=CLASS_MANAGER_API=http://10.0.2.2:8080` from `app/`. Release builds require HTTPS.

Apply all migrations in order, including [CR recovery](server/supabase/migrations/20261212200000_cr_recovery.sql), before deploying the matching API and distributing the updated app. Existing accounts can keep signing in with their current passwords.

## Tests

- Run `flutter analyze` and `flutter test` from `app/`.
- Set `CLASS_MANAGER_TEST_DATABASE_URL` to an isolated PostgreSQL test database with the migration applied. From `server/`, run `.\.venv\Scripts\python.exe -m unittest -v`.
