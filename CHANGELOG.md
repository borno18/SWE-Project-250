# Classync release notes

## [1.1.0+13](https://github.com/borno18/SWE-Project-250/releases/tag/v1.1.0) (16 December 2026)

This build uses the same API and migrations as 1.0.10. Open **Study planner** from the student dashboard. The planner uses the updates available when you open it. To fetch changes, return to the dashboard, refresh it and reopen the planner.

### Agenda

1. See the next seven days of weekly classes and dated events together, grouped by date.
2. Pick a date to check that day's schedule using the current semester's weekly pattern.
3. See how long remains until each event, updated every minute.
4. Find conflicting classes and exams. When an end time is missing, Classync can only check the start.
5. See the length of a break after a class with a known end time.
6. Hide past events with **Upcoming**.
7. Use **Deadlines** to see exams and unfinished assignments together.
8. Copy a filtered agenda to share as plain text.

### Library

9. Search across courses using words from titles, rooms, instructor names and URLs.
10. Narrow the results to one course.
11. Filter by update type, including weekly classes and notices.
12. Bookmark updates and resources, then find them in **Saved**.
13. Attach a private note to an update. Save an empty note to remove it.
14. Find all annotated items in **With notes**.
15. Mark notices read or unread and review unread notices across courses.
16. Mark assignments done or reopen them without changing the CR's record.
17. Find overdue assignments using their exact due time.
18. Browse teacher resources and student notes separately across courses.
19. Copy a resource URL without launching a browser.
20. Turn a course update into a personal task with its title and date filled in.

### Tasks and focus

21. Create and edit your own tasks, including work outside Classync.
22. Set optional due dates and see the nearest deadlines first.
23. Flag high-priority tasks and move them to the top.
24. See just today's tasks or catch up on overdue tasks.
25. Track completion with a progress bar and reopen finished work.
26. Clear completed tasks in one action.
27. Undo a single deletion or a bulk clear.
28. Run a 15, 25 or 50 minute focus timer with pause and reset.
29. Take a five-minute timed break without adding study minutes.
30. Set a daily study goal and track completed sessions against it.
31. Review daily study totals for the past seven days.

### Curriculum and CR tools

32. Search the curriculum by course name or code across semesters.
33. Filter the curriculum by enrollment status.
34. See credit totals by semester and across the filtered list. These totals include matching electives and do not measure credits earned.
35. Search the course roster by student name or registration number.
36. Isolate pending requests and see matching enrollment counts.
37. Sort roster entries by name within each group.
38. Duplicate a weekly class and adjust its day or time before adding it.
39. Undo and redo up to 50 draft changes, including spreadsheet imports, while the routine editor stays open.
40. Copy the validated weekly timetable as tab-separated rows for a spreadsheet.

Android builds now accept a local signing configuration. See the [signing instructions](README.md#build-an-android-apk) before distribution.

## [1.0.10+12](https://github.com/borno18/SWE-Project-250/releases/tag/v1.0.10) (12 December 2026)

CRs can recover access with their department, session and recovery code. Weekly classes line up in start-time order. The published APK uses the Android debug certificate for direct testing.

## Earlier source versions

These are source milestones from [the app manifest history](https://github.com/borno18/SWE-Project-250/commits/main/app/pubspec.yaml). Only versions with a GitHub release above have a linked download.

| Version | Change |
| --- | --- |
| 1.0.8+10 | Student recovery, batch timetable editing and clearer course updates |
| 1.0.4+6 | Support contact at the foot of each page |
| 1.0.3+5 | In-app support email |
| 1.0.2+4 | Classync branding and welcome screen |
| 1.0.1+3 | Material You themes and separate API validation |
| 1.0.0+2 | Initial project snapshot |
