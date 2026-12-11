# Class Manager demo walkthrough

## What to show

1. Open **CR login** with a demo CR account for a SWE batch. Open a course in its current semester and create an enrollment code.
2. Open **Student login** with a student account for the same batch. In **Courses**, choose the course and enter the code. The course shows **Pending**.
3. In the CR account, open the course's **Members** section and approve the request. Publish a class, exam, assignment, or resource link for the same course.
4. Refresh **Courses** in the student account. Open the approved course to see the update, then show **Curriculum** and **Menu → Class routine**.

The first CR signup claims its department and session, so use an existing demo CR or a test batch for the walkthrough.

## Where to start in the code

| File | What to explain |
| --- | --- |
| [main.dart](app/lib/main.dart) | `main` starts Flutter. `ClassManager` restores a saved session and chooses the welcome page, student screen, or CR dashboard. |
| [app_theme.dart](app/lib/app_theme.dart) | Defines light and dark Material themes, summary cards, and section headings. |
| [auth_screen.dart](app/lib/auth_screen.dart) | `LoginScreen` validates the form and chooses a signup or login endpoint. |
| [api.dart](app/lib/api.dart) | `Api.send` sends a JSON request. `Account` provides the session token on authenticated requests. |
| [student_screen.dart](app/lib/student_screen.dart) | Loads the student's profile, current courses, and updates. `enroll` sends the code and refreshes the screen. |
| [course_screens.dart](app/lib/course_screens.dart) and [update_tile.dart](app/lib/update_tile.dart) | Display course updates, links, and the weekly routine. Both roles use `UpdateTile` to display an update. |
| [cr_dashboard.dart](app/lib/cr_dashboard.dart) and [manage_course_screen.dart](app/lib/manage_course_screen.dart) | Show the CR's batch, generate codes, review requests, and publish updates. |
| [server_widgets.dart](app/lib/server_widgets.dart) | `ServerView` handles loading and refresh. `ServerForm` handles validation, saving, and errors. |
| [degree_data.dart](app/lib/degree_data.dart) and [cgpa_screen.dart](app/lib/cgpa_screen.dart) | Define shared labels and the session format check. The CGPA calculator weights each grade point by course credits. |
| [server.py](server/server.py) | Checks who is signed in, checks course access, and reads or writes PostgreSQL. |
| [validation.py](server/validation.py) | Checks account fields, schedule details, and resource links before a route writes them to the database. |
| [SQL migration](server/supabase/migrations/20261211191755_class_manager_batches.sql) | Creates the tables and inserts the SWE curriculum and four initial batches. |

## Trace one request

The **Enroll** button calls `StudentScreen.enroll`, which sends `POST /student/courses/<course_id>/request`. In `server.py`, `require('student')` checks the session. `request_enrollment` matches the student's department and session, current semester, course ID, and code. It then records the enrollment as `pending`.

The CR's **Approve** button updates that row to `approved`. Before doing so, `course_or_404` checks that the course belongs to the CR's batch. The student's next refresh calls `GET /student/home` and receives the new status.

## Explain the database

- **Catalog and batches.** `catalog` stores the SWE course definitions once. `cohorts` stores each batch's department, session, and current semester. `batch_courses` links a batch to the catalog and holds that batch's enrollment codes.
- **Accounts and sessions.** `students` stores student profiles and password hashes. `cr_accounts` uses the batch ID as its primary key, which allows one CR per batch. `logins` stores token hashes and expiration times.
- **Enrollment and updates.** `enrollments` records the student's status in a batch course. `updates` holds that course's classes, exams, assignments, and links.