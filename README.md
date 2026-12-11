# SWE Project-250 | Class Manager

Class Manager is a Flutter application for course enrollment and batch coordination. Students can find their semester's courses, request enrollment, and view class updates. Class representatives manage enrollment requests, schedules, and resources for their own batch.

## Features

| Student | Class representative (CR) |
| --- | --- |
| View available courses, the degree curriculum, and the class routine. | Set the current semester and generate course enrollment codes. |
| Submit an enrollment request with a course code and check its status. | Approve or decline enrollment requests. |
| Open approved courses to view classes, exams, assignments, and resource links. | Publish and manage classes, schedules, assignments, and resource links. |

SWE batches share a degree curriculum. Each batch has its own course enrollments, announcements, and CR account. Students from other departments can register and see a **Coming soon** message in their academic sections.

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
flutter run --dart-define=CLASS_MANAGER_API=https://class-manager-borno18-api.onrender.com
```

Use the [API status endpoint](https://class-manager-borno18-api.onrender.com/health) to check the hosted service. It may take about a minute to wake after being idle. [Render free plan](https://render.com/docs/free#spinning-down-on-idle)

To build the release APK, run this command from `app/`.

```sh
flutter build apk --release --dart-define=CLASS_MANAGER_API=https://class-manager-borno18-api.onrender.com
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

The API listens on port 8080. On the standard Android emulator, run `flutter run` from `app/` to use the local API.

## Tests

- Run `flutter analyze` and `flutter test` from `app/`.
- Set `CLASS_MANAGER_TEST_DATABASE_URL` to an isolated PostgreSQL test database with the migration applied. From `server/`, run `.\.venv\Scripts\python.exe -m unittest -v`.