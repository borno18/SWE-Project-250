# Classync রিপোজিটরি ও কোড নির্দেশিকা

SWE Project-250 · Android 1.0.4 · সোর্স কমিট 85ee3a7

Classync একই ব্যাচের শিক্ষার্থী ও শ্রেণি প্রতিনিধির (CR) কোর্সসংক্রান্ত কাজ এক জায়গায় আনে। শিক্ষার্থী কোর্সে যোগদানের আবেদন করে, রুটিন দেখে এবং অনুমোদিত কোর্সের আপডেট পায়। CR নিজের ব্যাচের সেমিস্টার, আবেদন, ক্লাস, পরীক্ষা, অ্যাসাইনমেন্ট ও রিসোর্স সামলায়। এই নথি দিয়ে অ্যাপের একটি বোতাম থেকে শুরু করে Flutter ফাংশন, API route ও ডেটাবেস পর্যন্ত অনুসরণ করা যাবে।

## ১। প্রযুক্তি ও দায়িত্ব

| প্রযুক্তি | কাজে লাগে | কোডে অবস্থান |
| --- | --- | --- |
| Flutter ও Dart | একই কোডে UI, নেভিগেশন, ফর্ম ও স্থানীয় state | [app/lib](../app/lib/) |
| Material 3 ও dynamic_color | Android-এর ওয়ালপেপার থেকে পাওয়া রং, আর তা না পাওয়া গেলে নীল প্যালেট | [app_theme.dart](../app/lib/app_theme.dart), [main.dart](../app/lib/main.dart) |
| http ও JSON | Flutter থেকে API কল, UTF-8 response পড়া | [api.dart](../app/lib/api.dart) |
| Flutter Secure Storage ও SharedPreferences | যথাক্রমে সেশন টোকেন ও ডার্ক মোডের পছন্দ | [main.dart](../app/lib/main.dart) |
| url_launcher | রিসোর্সের ওয়েব লিংক ব্রাউজারে খোলা | [update_tile.dart](../app/lib/update_tile.dart) |
| Python, Flask ও Waitress | route, validation, অনুমতি এবং HTTP সার্ভার | [server.py](../server/server.py), [requirements.txt](../server/requirements.txt) |
| Werkzeug ও Flask-Limiter | পাসওয়ার্ড হ্যাশ যাচাই ও নির্বাচিত authentication route-এ request limit | [server.py](../server/server.py) |
| Psycopg, PostgreSQL ও Supabase | parameterized SQL, transaction ও হোস্টেড relational database | [server.py](../server/server.py), [SQL migration](../server/supabase/migrations/20261211191755_class_manager_batches.sql) |
| Render ও GitHub | Render-এ API চলে। ব্যক্তিগত GitHub রিপোজিটরিতে সোর্স থাকে | [README](../README.md) |

**ডেটার পথ** · Android APK → HTTPS/JSON → Render-এ Flask API → Psycopg → Supabase PostgreSQL। ফলাফল উল্টো পথে Flutter-এ আসে। APK-তে API ঠিকানা থাকে। ডেটাবেসের connection string সার্ভারে থাকে।

রিপোজিটরির মূল ফোল্ডারে README ও ডেমোর নির্দেশিকা আছে। app/lib-এ অ্যাপের নিজস্ব Dart কোড, app/assets-এ ব্র্যান্ডের ছবি, app/test-এ Flutter পরীক্ষা এবং app/android-এ Android runner ও launcher resources। iOS, web, Windows, Linux ও macOS-এর runner ফোল্ডারও আছে। server/-এ API, validation, dependency তালিকা, integration test ও SQL migration আছে। .gitignore-এ স্থানীয় credential, virtual environment ও build output বাদ দেওয়ার নিয়ম আছে।

## ২। স্ক্রিনের মানচিত্র

~~~text
অ্যাপ চালু → saved token থাকলে GET /session
            ├─ Student → Dashboard | Courses | Curriculum | Menu
            │                        └─ অনুমোদিত কোর্স → আপডেট ও রিসোর্স
            │                                             Menu → Routine / CGPA / Profile
            ├─ CR → CR dashboard → Manage course → Code / Members / Updates
            └─ নতুন সাইন-ইন → Welcome → Student login / CR login → Create new account
~~~

| UI-তে যা দেখা যায় | Dart ফাংশন বা widget | পরের ধাপ |
| --- | --- | --- |
| অ্যাপ চালু, loading ও retry | main(), initState(), restoreLogin(), activeScreen() | টোকেন থাকলে /session, এরপর role অনুযায়ী গন্তব্য |
| Student login / CR login | WelcomeScreen.openLogin() | Navigator.push দিয়ে LoginScreen, cr পতাকা দিয়ে role নির্বাচন |
| Create new account | openSignup(), LoginScreen.build(), input() | signup পতাকায় নতুন ফর্ম, validator ও input formatter সক্রিয় |
| Log in / Create account | LoginScreen.submit() | শিক্ষার্থীর /login/student বা /signup, CR-এর /login/cr বা /signup/cr |
| Dashboard ও Refresh | StudentScreen.load(), buildHome(), dashboard(), nextUpdate() | /student/home থেকে প্রোফাইল, কোর্স ও আপডেট। বর্তমান সেমিস্টারের পরবর্তী পরীক্ষা, অ্যাসাইনমেন্ট, ক্লাস দেখা যায় |
| Courses / Enroll | coursesPage(), enroll(), editOnServer() | কোড লিখে /student/courses/{id}/request, তারপর refresh |
| Enrolled course | StudentScreen.open(), CourseUpdates.build(), UpdateTile.build() / openLink() | home response থেকে course_id অনুযায়ী আপডেট। Teacher’s resources ও Student notes আলাদা তালিকা |
| Curriculum / Coming soon | curriculumPage(), comingSoonPage() | কোর্স কোড, নাম ও ক্রেডিট সেমিস্টারভিত্তিক ExpansionTile-এ |
| Menu / Class routine | menu(), open(), RoutineScreen.build() | বর্তমান সেমিস্টারের সাপ্তাহিক ও তারিখভিত্তিক ক্লাস আলাদা করে |
| Menu / Estimated CGPA | CgpaScreen.numberField(), calculate() | ইনপুট যাচাই ও ক্রেডিট-ওজনযুক্ত হিসাব ফোনে হয় |
| Menu / Profile / Dark mode | menu(), open(), changeTheme() | প্রোফাইল home response থেকে আসে। থিমের পছন্দ স্থানীয়ভাবে জমা হয় |
| CR dashboard | CrDashboard.build(), changeSemester(), changePassword() | /cr/home, /cr/semester, /cr/password। চলতি সেমিস্টারের গ্রুপ প্রথমে খোলা |
| Manage course / Generate বা Replace code | ManageCourseScreen.build(), action() | /cr/courses/{id} থেকে তালিকা। /code-এ POST দিয়ে নতুন কোড |
| Manage course / Members | ManageCourseScreen.decide() | /members/{registration}-এ approve বা decline। সফল হলে তালিকা আবার আনে |
| Manage course / Publish, Edit, Delete | publish(), UpdateEditor.build(), deleteUpdate() | updates route-এ POST বা DELETE। মুছতে confirmation dialog |
| পৃষ্ঠার নিচের সহায়তা বার্তা | SupportNote.build() | SelectableText ও SafeArea। Student tabs-এ navigation bar-এর ওপরে |
| Log out | logout(), clearSavedLogin() | স্থানীয় টোকেন মুছে /logout দিয়ে সার্ভারের টোকেন বাতিল করার চেষ্টা |

### Flutter-এর শেয়ার করা কোড

- [main.dart](../app/lib/main.dart)-এ saveLogin() টোকেন জমা দিয়ে active account সেট করে। restoreLogin() 401 পেলে টোকেন সরায়। অন্য API error হলে retry বা অন্য অ্যাকাউন্ট ব্যবহারের সুযোগ দেয়। dispose() নিজের তৈরি HTTP client বন্ধ করে।
- [api.dart](../app/lib/api.dart)-এ Record হলো String key-যুক্ত JSON map-এর type alias। records() response-এর list-কে record তালিকা হিসেবে পড়ে। Api.send() URL, JSON body, Bearer header, timeout ও error message সামলায়। Account.get(), post(), delete() একই নিয়মে টোকেন যোগ করে।
- [server_widgets.dart](../app/lib/server_widgets.dart)-এ ServerView.initState() প্রয়োজন হলে resume listener বসায়, dispose() তা সরায়, refresh() নতুন Future সেট করে এবং build() FutureBuilder-এ loading, data বা retry দেখায়। StudentScreen resume ও tab বদলালেও refresh করে। ServerForm.submit() validate ও save করে, কাজ চলার সময় duplicate submit আটকে রাখে এবং ব্যর্থ হলে ফর্মেই error দেখায়। textEntry() ও dropdownEntry() একই ধরনের ফিল্ড তৈরি করে। showMessage() SnackBar দেখায়।
- [degree_data.dart](../app/lib/degree_data.dart)-এ department, semester, weekday, update type ও resource section-এর label, validSession() এবং CGPA হিসাবের Course class আছে। পূর্ণ curriculum ডেটাবেসের catalog থেকে আসে।
- [app_theme.dart](../app/lib/app_theme.dart)-এ appTheme(), SectionHeading ও SummaryCard একই থিম, শিরোনাম ও তথ্যকার্ড বিভিন্ন স্ক্রিনে ব্যবহার করতে দেয়। [support_note.dart](../app/lib/support_note.dart)-এ সহায়তা বার্তাটি এক জায়গায় লেখা।

## ৩। Backend route ও সহায়ক ফাংশন

নিচের route-গুলো [server.py](../server/server.py)-এ খুঁজে পাওয়া যাবে। {id} হলো নির্দিষ্ট ব্যাচের course ID।

| HTTP route | Python ফাংশন | কাজ |
| --- | --- | --- |
| GET /health | health() | cohorts টেবিলে query করে সংযোগ যাচাই |
| POST /signup | signup() | Student তৈরি ও session token ফেরত |
| POST /login/student | student_login() | registration ও password যাচাই |
| POST /signup/cr | cr_signup() | cohort খুঁজে বা বানিয়ে CR account claim ও course mapping তৈরি |
| POST /login/cr | cr_login() | department, session ও password যাচাই |
| GET /session | session_info() | বৈধ token-এর role ফেরত |
| POST /logout | logout() | বর্তমান token hash বাতিল |
| POST /cr/password | change_cr_password() | পুরোনো পাসওয়ার্ড যাচাই, নতুন hash লেখা ও অন্য CR session বাতিল |
| GET /student/home | student_home() | profile, semester, curriculum, enrollment status ও অনুমোদিত update পাঠানো |
| POST /student/courses/{id}/request | request_enrollment() | নিজের ব্যাচ, চলতি সেমিস্টার ও কোড মিলিয়ে pending আবেদন |
| GET /cr/home | cr_home() | CR-এর cohort ও course list |
| POST /cr/semester | change_semester() | নিজের cohort-এর চলতি সেমিস্টার বদল |
| GET /cr/courses/{id} | course_detail() | course, members ও updates |
| POST /cr/courses/{id}/code | rotate_code() | নতুন দশ অক্ষরের uppercase hex code |
| POST /cr/courses/{id}/members/{registration} | decide() | pending row approve বা delete |
| POST /cr/courses/{id}/updates | publish_update() | নতুন update row |
| POST /cr/courses/{id}/updates/{update_id} | edit_update() | কোর্সের নির্দিষ্ট update সম্পাদনা |
| DELETE /cr/courses/{id}/updates/{update_id} | delete_update() | কোর্সের নির্দিষ্ট update মুছে ফেলা |

create_app() Flask, rate limit, request hooks ও error handler বসায়। db() প্রতি request-এ প্রয়োজন হলে PostgreSQL connection খুলে class_manager schema ব্যবহার করে। close_database() connection বন্ধ করে। rows() result-কে JSON-এ পাঠানোর মতো dict তালিকা বানায়। body() JSON object নেয়। set_database() request context-এ connection string ধরে। response_headers() no-store এবং অনুমোদিত web origin-এর CORS header দেয়। database_unavailable() ও api_error() JSON error দেয়।

new_login() random token তৈরি করে, মেয়াদোত্তীর্ণ session সরায় এবং token_hash() দিয়ে তৈরি SHA-256 hash ও ১২ ঘণ্টার মেয়াদ সংরক্ষণ করে। require() Bearer header, hash, expiry ও role পরীক্ষা করে g.login সেট করে। my_cohort() CR-এর cohort বের করে। course_or_404() course ID-এর পাশাপাশি session থেকে পাওয়া CR cohort ID মিলিয়ে দেখে।

[validation.py](../server/validation.py)-এ field() text-এর ধরন, দৈর্ঘ্য ও ফাঁকা অংশ পরীক্ষা করে। department_session() অনুমোদিত বিভাগ এবং 2022-23-এর মতো পরপর দুই বছরের format দেখে। password_field() ফাঁকা পাসওয়ার্ড ও দৈর্ঘ্য পরীক্ষা করে। running_semester() আটটি semester option যাচাই করে। update_values() update-এর ধরন অনুযায়ী field নেয়। Class, exam ও assignment-এ date, ২৪ ঘণ্টার time এবং room বা venue লাগে। Weekly class-এ date-এর জায়গায় Sunday থেকে Saturday পর্যন্ত day লাগে। Resource-এ category ও HTTP/HTTPS URL লাগে।

## ৪। ডেটাবেসের সম্পর্ক

| টেবিল বা view | মূল key ও সম্পর্ক | আলাদা রাখার কারণ |
| --- | --- | --- |
| cohorts | id primary key, department ও session মিলে unique | একই বিভাগের একাধিক ব্যাচের চলতি সেমিস্টার আলাদা |
| students | registration primary key, text | প্রথমে 0 থাকলে তা অক্ষুণ্ণ থাকে |
| cr_accounts | cohort_id একই সঙ্গে primary ও foreign key | একটি ব্যাচে সর্বোচ্চ একটি CR account |
| logins | token_hash primary key, expiry ও role অনুযায়ী user reference | মেয়াদ শেষ করা ও পৃথক token বাতিল করা যায় |
| catalog | id, department/semester/code মিলে unique | SWE কোর্সের নাম, কোড ও ক্রেডিট একবার রাখা হয় |
| batch_courses | id, cohort_id ও catalog_id মিলে unique | একই catalog course-এর ব্যাচভিত্তিক ID ও code থাকে |
| courses | catalog ও batch_courses-এর SQL view | query-তে course metadata ও ব্যাচের তথ্য একসঙ্গে পাওয়া যায় |
| enrollments | registration ও course_id মিলে primary key | একই কোর্সে একই শিক্ষার্থীর duplicate আবেদন আটকায় |
| updates | id primary key, course_id foreign key | প্রতিটি ব্যাচের course অনুযায়ী schedule ও resource থাকে |

প্রাথমিক SWE ব্যাচগুলোর চলতি সেমিস্টার migration-এ 2022-23 → 4-1, 2023-24 → 3-1, 2024-25 → 2-2, 2025-26 → 1-2। এগুলো প্রাথমিক ডেটা। CR পরে সেমিস্টার বদলাতে পারে। অন্য বিভাগেও account খোলা যায়। তাদের academic data-এর জায়গায় Coming soon ফেরে।

## ৫। একটি আবেদন শুরু থেকে শেষ পর্যন্ত

1. CR Manage course থেকে code তৈরি করে। API course-এর batch মিলিয়ে batch_courses-এ code লেখে।
2. Student Courses → Enroll থেকে code দেয়। Flask token থেকে registration বের করে। SQL একই department, session, current semester, course ID ও code মেলায়।
3. মিললে enrollments-এ pending row তৈরি হয়। পরে একই আবেদনে 409 আসে। ভুল কোড বা চলতি সেমিস্টারের বাইরে হলে 400 আসে।
4. CR Members থেকে Approve চাপলে decide() শুধু pending row-কে approved করে। Decline চাপলে pending row মুছে যায়, ফলে শর্ত মিললে আবার আবেদন করা যায়।
5. Student Refresh করলে /student/home থেকে নতুন status আসে। অনুমোদিত কোর্স Enrolled courses-এ দেখা যায়। Exam, assignment ও resources কোর্সভিত্তিক অনুমোদনের ওপর নির্ভর করে। চলতি সেমিস্টারের অন্তত একটি অনুমোদিত কোর্স থাকলে ব্যাচের চলতি সেমিস্টারের class ও weekly routine-ও পাওয়া যায়।

## ৬। নকশার কারণ ও বর্তমান সীমা

- UI দ্রুত ভুল ধরতে validator ব্যবহার করে। মোবাইল অ্যাপ পাশ কাটিয়েও API-তে request আসতে পারে, তাই সার্ভার একই ইনপুট ও অনুমতি আবার যাচাই করে। PostgreSQL constraint শেষ পর্যন্ত ডেটার সম্পর্ক ও uniqueness ধরে রাখে।
- SQL parameter binding ইনপুটকে query text থেকে আলাদা রাখে। CR claim ও password change-এ transaction এবং row lock একাধিক request-এর সময় ডেটার সামঞ্জস্য বজায় রাখতে সাহায্য করে।
- একটি batch প্রথম যে CR account খোলে সে claim করতে পারে। পরিচয় যাচাইয়ের আলাদা admin approval নেই। ক্লাসের ডেমোতে বিদ্যমান demo CR বা অনুমোদিত test batch ব্যবহার করা ভালো।
- ServerView-তে ভবিষ্যৎ ফলাফল state-এ রাখায় প্রতিটি build-এ নতুন HTTP request শুরু হয় না। ডেটা refresh, app resume ও নির্দিষ্ট UI action-এ আবার আসে। Push notification বা পূর্ণ offline sync নেই।
- Assignment deadline এবং schedule-এর সময় date ও time হিসেবে রাখা হয়। Dashboard ফোনের local time দিয়ে upcoming item বেছে নেয়। আলাদা time-zone conversion নেই।
- CGPA চলতি কোর্সে নির্বাচিত grade, আগের CGPA এবং completed credits থেকে হিসাব করে। ফলাফল অনুমান, অফিসিয়াল transcript ডেটা নয়। যেমন, আগে ৬ ক্রেডিটে ৩.০০ এবং নতুন ২ ক্রেডিটে A+ হলে (৬ × ৩.০০ + ২ × ৪.০০) ÷ ৮ = ৩.২৫।

## ৭। চালানো ও যাচাই

- app/ থেকে flutter pub get, flutter analyze এবং flutter test চালানো যায়। Android emulator-এ স্থানীয় API-এর fallback 10.0.2.2:8080। ফোনে বিতরণের release build-এ CLASS_MANAGER_API দিয়ে live HTTPS ঠিকানা দিতে হয়।
- server/ থেকে API চালাতে server-only CLASS_MANAGER_DATABASE_URL এবং migration প্রয়োগ করা database লাগে। Integration test-এর জন্য CLASS_MANAGER_TEST_DATABASE_URL দিয়ে আলাদা পরীক্ষামূলক PostgreSQL দিন।
- Flutter test-এ mock HTTP client দিয়ে session format, CR signup, student session restore, enrollment ও CGPA যাচাই করা হয়। Python integration test-এ signup ও restore, cohort সীমা, seed data এবং password change-এর পর অন্য session বাতিল হওয়া পরীক্ষা করা হয়।
- বর্তমান release-এর /health পরীক্ষা DB query পর্যন্ত পৌঁছায়। এটি account signup, enrollment বা grade calculation-এর সব নিয়ম যাচাই করে না। পূর্ণ ডেমোর ধাপ [DEMO.md](../DEMO.md)-এ আছে।
