# Classync ভাইভা প্রস্তুতি

SWE Project-250 · সোর্স কমিট 85ee3a7

প্রতিটি উত্তরের সঙ্গে সংশ্লিষ্ট স্ক্রিন বা কোড খুঁজে দেখুন। ভাইভায় প্রথমে এক বাক্যে কাজটি বলুন। এরপর শিক্ষক চাইলে বোতাম থেকে API ও SQL পর্যন্ত দেখান। পূর্ণ route ও টেবিলের তালিকা [রিপোজিটরি নির্দেশিকায়](Classync-repository-guide-bn.md) আছে।

## ১। অ্যাপ ও ডেমো

**১। অ্যাপটি কী সমস্যা সমাধান করে?**\
এক ব্যাচের শিক্ষার্থী যেন কোর্সে যোগ দিতে, ক্লাসের সময় জানতে ও কোর্সের রিসোর্স খুঁজতে পারে। CR একই অ্যাপ থেকে নিজের ব্যাচের আবেদন ও আপডেট সামলায়।

**২। Student আর CR-এর পার্থক্য কী?**\
Student আবেদন করে এবং অনুমোদিত তথ্য দেখে। CR নিজের batch course-এ code তৈরি, আবেদন approve/decline এবং update publish/edit/delete করে। সার্ভার উভয় role-এর অনুমতি যাচাই করে।

**৩। দুই ধরনের login-এ কী লাগে?**\
Student-এর registration number ও password। CR-এর department, academic session ও password। CR account খোলার সময় current semester-ও লাগে। [auth_screen.dart](../app/lib/auth_screen.dart)

**৪। শিক্ষার্থী নতুন account কীভাবে খুলবে?**\
Student login → Create new account। নাম, registration, department, session ও password পূরণ করলে /signup কল হয়। সফল হলে session token ফেরে এবং Dashboard খোলে।

**৫। ডেমোতে শুরু থেকে শেষ পর্যন্ত কী দেখাবেন?**\
একই SWE ব্যাচের demo CR ও student নিন। CR চলতি সেমিস্টারের একটি course-এ code বানাবে। Student code দিয়ে আবেদন করলে Pending দেখাবে। CR অনুমোদন দিয়ে update প্রকাশ করবে। Student refresh করে কোর্স, রিসোর্স ও রুটিন দেখাবে। আগেই ব্যবহার করা কোর্সে duplicate এড়াতে demo account-এর আবেদন অবস্থা দেখে নিন।

**৬। Dashboard-এ কী দেখায়?**\
নাম, registration, department, session, current semester এবং সামনে থাকা exam, assignment ও class। কোনো আসন্ন item না থাকলে Nothing scheduled দেখায়।

**৭। কোর্সের তালিকা আর Curriculum কি একই?**\
Courses-এ অনুমোদিত কোর্স এবং চলতি সেমিস্টারের আবেদনযোগ্য কোর্স দেখা যায়। Curriculum-এ সম্পূর্ণ SWE catalog সেমিস্টার ও elective অনুযায়ী দেখা যায়।

**৮। CR কোথায় class বা assignment যোগ করবে?**\
CR dashboard → Manage course → Publish course update। Type বদলালে UpdateEditor প্রয়োজনীয় field দেখায়। Assignment-এর date ও time-কে deadline হিসেবে দেখায়।

**৯। Resource কি ফাইল upload করে?**\
CR একটি HTTP/HTTPS link দেয় এবং Teacher’s resources বা Student notes বেছে নেয়। ট্যাপ করলে অ্যাপ external browser-এ লিংক খোলে। [update_tile.dart](../app/lib/update_tile.dart)

**১০। অন্য department বেছে নিলে কী হবে?**\
Account খোলা যায়। ঐ বিভাগের academic sections-এ Coming soon আসে, কারণ migration-এ শুধু SWE catalog আছে। মেনু ও profile ব্যবহার করা যায়।

**১১। সাপোর্ট বার্তা কোথায়?**\
অ্যাপের পৃষ্ঠার নিচে। Student-এর tab bar থাকলে তার ওপর। SupportNote-এ একই লেখা রাখা হয়েছে, যাতে email বদলাতে এক ফাইলেই edit করা যায়।

## ২। Flutter কোড খুলে জিজ্ঞেস করতে পারেন

**১২। অ্যাপের entry point কোথায়?**\
main.dart-এর main() Flutter binding প্রস্তুত করে, SharedPreferences নেয় এবং runApp() চালায়। ClassManager session অবস্থা অনুযায়ী প্রথম স্ক্রিন বেছে নেয়।

**১৩। StatelessWidget ও StatefulWidget কোথায় ব্যবহার হয়েছে?**\
WelcomeScreen ও SupportNote নিজের পরিবর্তনশীল state রাখে না, তাই StatelessWidget। LoginScreen form submission-এর busy/error state রাখে। StudentScreen নির্বাচিত tab ধরে রাখে। তাই দুটিই StatefulWidget।

**১৪। Navigator.push ও pop এখানে কী করে?**\
Welcome থেকে LoginScreen এবং LoginScreen থেকে signup খুলতে route push হয়। সফল হলে pop-এর সঙ্গে Account ফেরে। Welcome callback দিয়ে root state-এ সেটা save করে।

**১৫। submit() লাইন ধরে কী করে?**\
saving বা validation failure থাকলে বের হয়। form.save() দিয়ে field map ভরে। role ও signup flag দেখে endpoint বেছে JSON পাঠায়। সফল হলে Account ফেরায়। ApiError হলে message দেখায়। finally-তে saving flag সরায়, যদি widget mounted থাকে।

**১৬। async, await ও mounted একসঙ্গে কেন?**\
await HTTP response বা storage-এর ফলের জন্য অপেক্ষা করে। ততক্ষণে user স্ক্রিন ছেড়ে দিতে পারে। mounted দেখে নিশ্চিত হয় যে তখনও setState() বা navigation করা যাবে।

**১৭। form.validate() ও form.save()-এর পার্থক্য কী?**\
validate() প্রতিটি validator চালিয়ে error দেখায়। save() প্রতিটি onSaved চালিয়ে গ্রহণযোগ্য value request payload-এ রাখে।

**১৮। registration number String কেন?**\
এটি পরিচয় নম্বর। text হিসেবে রাখলে প্রথমের zero থাকে। digits-only formatter ও server regex অঙ্ক ছাড়া অন্য character আটকায়।

**১৯। 2022-24 কেন অগ্রহণযোগ্য? 2099-00?**\
ফরম্যাট চার অঙ্ক, hyphen, দুই অঙ্ক। শেষ দুই অঙ্ক পরের বছরের হতে হবে। তাই 2022-24 ভুল। 2099-00 গ্রহণযোগ্য, কারণ 2100-এর শেষ দুই অঙ্ক 00।

**২০। Api.send() কীভাবে কাজ করে?**\
Base URL ও path মেলায়, প্রয়োজনে Bearer token ও JSON body বসায়, HTTP response পড়ার পর UTF-8 JSON decode করে। Timeout, network failure ও server error-কে ApiError হিসেবে দেখায়।

**২১। Account.get(), post(), delete() আলাদা কেন?**\
UI কোন HTTP method ব্যবহার করছে তা স্পষ্ট হয়। wrapper-টি একই পদ্ধতিতে session token জুড়ে দেয়।

**২২। FutureBuilder কেন? Future কোথায় রাখা হয়?**\
Loading, data ও error দেখানোর জন্য। ServerView Future-টি state-এ ধরে। refresh() সেটি বদলায়। প্রতিটি rebuild-এ API call দিলে অপ্রয়োজনীয় request হতো।

**২৩। pull-to-refresh আছে কি? নতুন তথ্য কখন আসে?**\
Student app bar-এর Refresh বোতাম আছে। tab বদলালে, app resume হলে ও আবেদন পাঠানোর পর student data আবার আসে। CR dashboard ও Members-এ refresh action আছে। server push নেই।

**২৪। Next exam কীভাবে বেছে নেয়?**\
nextUpdate() kind ও চলতি semester মেলায়। date/time parse করে অতীতের item বাদ দেয় এবং প্রথম ভবিষ্যৎ item নেয়। SQL তালিকা date, time ও ID অনুযায়ী সাজিয়ে পাঠায়।

**২৫। Weekly class আর তারিখভিত্তিক class কীভাবে আলাদা?**\
Weekly class-এ weekday থাকে, যেমন 0 মানে Sunday। Dated class-এ নির্দিষ্ট date থাকে। RoutineScreen দুই ধরনের row আলাদা দেখায়।

**২৬। থিমের অবস্থা কোথায় যায়?**\
Student menu থেকে changeTheme() root state আপডেট করে। SharedPreferences-এ boolean রাখায় অ্যাপ আবার চালালেও পছন্দ থাকে। Android রং দিতে পারলে dynamic color ব্যবহার হয়। fallback হিসেবে seed থেকে রং আসে।

**২৭। Token আর থিম একই জায়গায় রাখা হয়নি কেন?**\
টোকেন দিয়ে API session ব্যবহার করা যায়, তাই Secure Storage-এ রাখা হয়। ডার্ক মোড একটি সাধারণ preference, তাই SharedPreferences যথেষ্ট।

**২৮। CGPA-এর সূত্র এবং নমুনা বলুন।**\
আগের CGPA × completed credits, সঙ্গে নির্বাচিত প্রতিটি কোর্সের grade point × credits যোগ করে মোট credits দিয়ে ভাগ। আগে ৬ credits-এ ৩.০০, পরে ২ credits-এ A+ হলে ২৬ ÷ ৮ = ৩.২৫। Skip করা course denominator-এও যায় না।

**২৯। হিসাবের সময় ভুল data দিলে কী হবে?**\
Negative/অসীম credit বা CGPA, ৪-এর বেশি current CGPA, grade নির্বাচন না করা কিংবা মোট credits শূন্য হলে UI error দেখায়। ফলে ভাগ বা ফলাফল দেখানোর আগে input যাচাই হয়।

## ৩। Flask API ও ডেটাবেস

**৩০। APK কি সরাসরি PostgreSQL-এ যায়?**\
ফোন Render-এর Flask API-তে HTTPS request করে। Flask Psycopg দিয়ে Supabase PostgreSQL-এ যায়। Connection string সার্ভারে থাকে। APK-তে API ঠিকানা থাকে।

**৩১। Flask route-এর ওপর require() কী করে?**\
Authorization header থেকে Bearer token নেয়, SHA-256 hash করে logins-এ খোঁজে, মেয়াদ ও প্রয়োজনীয় role পরীক্ষা করে। বৈধ হলে g.login-এ identity পাওয়া যায়।

**৩২। 400, 401, 403, 404, 409 ও 429 কখন আসে?**\
400 ভুল input বা code। 401 ভুল login বা শেষ হয়ে যাওয়া token। 403 ভুল role। 404 নির্দিষ্ট batch-এর বাইরে থাকা course বা আর না থাকা row। 409 duplicate account বা enrollment। 429 rate limit অতিক্রম করলে।

**৩৩। Password আর token-এর hash কীভাবে আলাদা?**\
Password-এর জন্য Werkzeug-এর password hashing ও verification আছে। Server নিজেই উচ্চ entropy-র random token বানিয়ে তার SHA-256 hash রাখে। Client মূল token পায় এবং HTTPS-এ পাঠায়।

**৩৪। Session কতক্ষণ থাকে? Logout করলে কী হয়?**\
Server session-এর মেয়াদ ১২ ঘণ্টা। Logout স্থানীয় token সরিয়ে /logout কল করে সার্ভারের row মুছতে চেষ্টা করে। নেটওয়ার্ক বন্ধ থাকলে স্থানীয় সাইন-আউট হয়। সার্ভারের row তখন মেয়াদ পর্যন্ত থাকতে পারে।

**৩৫। CR password বদলালে অন্য ডিভাইসে কী হয়?**\
পুরোনো password যাচাইয়ের পর নতুন hash লেখা হয়। একই transaction-এ ঐ CR-এর অন্য token মুছে যায়। যে session থেকে পরিবর্তন করা হয়েছে সেটি রাখা হয়।

**৩৬। অন্য batch-এর course ID পাঠালে কী হবে?**\
course_or_404() ID-এর সঙ্গে টোকেনের CR cohort-ও মেলায়। course ID জানা থাকলেও অন্য batch-এর route কাজ করবে না। Student enrollment SQL-ও student-এর department, session এবং current semester মেলায়।

**৩৭। এক batch-এ দুইজন CR signup একসঙ্গে করলে কী হবে?**\
CR account-এর primary key হলো cohort_id। Backend transaction-এ cohort row lock করে claim চালায়। একজন সফল হলে অন্যজন conflict পায়।

**৩৮। যে কেউ প্রথমে CR account খুলে ফেলতে পারে?**\
বর্তমান version-এ batch-এর প্রথম সফল CR signup সেটি claim করে। CR পরিচয় যাচাই বা invite flow নেই। প্রশাসনিক ব্যবহারে যাচাইকৃত CR invite বা অনুমোদন যোগ করা একটি পরবর্তী উন্নতি হতে পারে।

**৩৯। enrollment code দিলে সঙ্গে সঙ্গে course খোলে?**\
সঠিক code pending আবেদন তৈরি করে। CR-এর অনুমোদনের পরে course Enrolled courses-এ আসে। Code whitespace trim ও uppercase করে মেলানো হয়।

**৪০। নতুন code তৈরি করলে পুরোনো আবেদন কী হয়?**\
batch_courses-এর code field বদলায়। আগের pending বা approved row enrollments-এ থাকে। পরবর্তী আবেদনে নতুন code লাগে।

**৪১। Decline করলে status কি declined হয়? আবার আবেদন করা যায়?**\
বর্তমান schema-তে pending ও approved আছে। Decline pending row মুছে দেয়। তাই code এবং চলতি semester বৈধ থাকলে পুনরায় আবেদন করা যায়।

**৪২। অনুমোদন ছাড়া রুটিন দেখা যায় কি?**\
চলতি সেমিস্টারের কোনো course-এ approved enrollment থাকলে ঐ ব্যাচের চলতি সেমিস্টারের class ও weekly routine পাওয়া যায়। Exam, assignment ও resource-এর জন্য সংশ্লিষ্ট course-এর approval লাগে।

**৪৩। SQL injection প্রতিরোধের জন্য কোডে কী দেখাবেন?**\
Query-তে %s placeholder আর argument tuple আলাদা দেওয়া হয়েছে। Psycopg parameter bind করে। নাম, code বা ID string জুড়ে SQL তৈরি করা হয় না। [server.py](../server/server.py)

**৪৪। Primary key, foreign key ও unique constraint-এর উদাহরণ দিন।**\
students.registration একটি primary key। batch_courses.catalog_id catalog-এর foreign key। cohorts-এর department + session জোড়া unique। enrollments-এর registration + course_id যৌথ primary key।

**৪৫। catalog ও batch_courses দুটো কেন?**\
catalog-এ কোর্সের নাম, code ও credits একবার রাখা হয়। batch_courses একই course-এর আলাদা cohort, ID ও enrollment code ধরে। ফলে এক ব্যাচের update অন্য ব্যাচে যায় না।

**৪৬। courses view কী? table থেকে পার্থক্য কী?**\
courses হলো query-তে ব্যবহার করার জন্য catalog ও batch_courses join-এর নাম দেওয়া ফল। Enrollment code-এর মূল row থাকে batch_courses-এ। View আলাদা করে ঐ data copy করে রাখে না।

**৪৭। আপডেটের তারিখ আর সময় কীভাবে যাচাই করে?**\
Date ISO YYYY-MM-DD এবং calendar-valid হতে হয়। Time HH:MM, ২৪ ঘণ্টার format। Weekly-তে 0–6 weekday। Resource-এর URL-এ http বা https ও hostname লাগে। [validation.py](../server/validation.py)

**৪৮। client-side validation থাকলেও server-side validation কেন?**\
Flutter app field error দ্রুত দেখাতে পারে। অন্য client থেকেও API call আসতে পারে, তাই সার্ভার ইনপুট ও permission যাচাই করে। DB constraint logical সম্পর্কও ধরে রাখে।

**৪৯। 2022-23 সেশন আর লগইন session কি একই?**\
2022-23 হলো academic cohort। Login session হলো token-এর মেয়াদ ও পরিচয়। একটিতে ব্যাচ নির্ধারণ হয়, অন্যটি API-তে প্রবেশের অনুমতি দেয়।

## ৪। বিল্ড, পরীক্ষা ও সীমাবদ্ধতা

**৫০। Emulator-এ localhost-এর বদলে 10.0.2.2 কেন আছে?**\
Android emulator-এর localhost হলো emulator নিজে। স্ট্যান্ডার্ড Android emulator-এ 10.0.2.2 দিয়ে host কম্পিউটারের loopback-এ যাওয়া যায়। বিতরণের APK-তে build-এর সময় CLASS_MANAGER_API দিয়ে live HTTPS URL দেওয়া হয়।

**৫১। /health 200 এলে কী প্রমাণ হয়?**\
HTTP endpoint সাড়া দিয়েছে এবং PostgreSQL-এ query সফল হয়েছে। এতে signup, login, enrollment ও UI আলাদাভাবে পরীক্ষা হয়ে যায় না।

**৫২। Render-এ প্রথম request দেরি করলে কী বলবেন?**\
Deploy idle থাকলে service চালু হতে সময় লাগতে পারে। API client Render host-এর জন্য ৯০ সেকেন্ড timeout দেয়। প্রয়োজনে demo শুরুর আগে health endpoint খুলে response দেখে নিন।

**৫৩। কোন পরীক্ষা আছে?**\
flutter analyze static checks করে। Flutter tests mock API দিয়ে signup, restore, enrollment, format ও CGPA যাচাই করে। Python integration tests আলাদা PostgreSQL-এ batch scope, seeded semester ও password পরিবর্তনের পরে token revoke পরীক্ষা করে।

**৫৪। APK আর GitHub repository-র পার্থক্য কী?**\
APK হলো Android-এ install করা build artifact। Repository-তে source, dependency, migration, test ও documentation আছে। GitHub repository private হলেও শিক্ষার্থীরা APK দিয়ে live API ব্যবহার করতে পারে।

**৫৫। Internet চলে গেলে কী কাজ করবে?**\
Theme preference ডিভাইসে থাকে। চালু থাকা screen-এ পাওয়া data কিছু সময় থাকতে পারে। নতুন sign-in বা server update আনতে সংযোগ দরকার। পূর্ণ offline database নেই।

**৫৬। ১০০০ জন একসঙ্গে ব্যবহার করলে কীভাবে যাচাই করবেন?**\
বর্তমান demo ও integration tests দিয়ে এত concurrent user সামলানোর প্রমাণ পাওয়া যায় না। Load test-এ response time, error rate ও DB connection মাপতে হবে। বর্তমান code প্রতি request-এ প্রয়োজন হলে DB connection খোলে। ফলাফলের ভিত্তিতে pooling, caching বা deployment capacity বিবেচনা করা যায়।

**৫৭। Schedule ভুল সময় দেখালে কোন কোড দেখবেন?**\
UpdateEditor-এ input ও validation.py-তে date/time format, তারপর student_screen.dart-এর nextUpdate() দেখব। সময় আলাদা date/time string এবং comparison ডিভাইসের local clock-এ হয়। একাধিক time zone সমর্থন করতে timezone-aware data দরকার।

**৫৮। বাস্তবে ব্যবহারের জন্য পরের কাজ কী হতে পারে?**\
CR-এর পরিচয় যাচাই, account recovery এবং অন্য department-এর curriculum যোগ করা। এগুলো বর্তমান demo-তে দেখানো feature-এর বাইরে।

**৫৯। কোডের কোন অংশ আপনি নিজে ব্যাখ্যা করতে পারবেন?**\
যে অংশ বুঝেছেন সেটি নির্দিষ্ট করুন। যেমন Enroll-এর onPressed থেকে শুরু করে endpoint ও SQL দেখান। যে অংশ লিখেছেন, সংশোধন করেছেন বা বুঝতে সহায়তা নিয়েছেন, সে বিষয়ে নিজের অভিজ্ঞতা অনুযায়ী সৎভাবে বলুন।

## ৫। শিক্ষক কোড খুলে দিলে এই পাঁচ জায়গা চিনুন

| খুলতে পারেন | কোথা থেকে ব্যাখ্যা শুরু করবেন |
| --- | --- |
| main.dart | main() → restoreLogin() → activeScreen() |
| auth_screen.dart | button callback → validate → save → endpoint → Navigator.pop |
| student_screen.dart | enroll() → editOnServer() → Account.post() → refresh() |
| manage_course_screen.dart | decide() → action() → server result → সদস্য তালিকা আবার লোড |
| server.py ও SQL migration | require() → cohort scope → SQL parameter → primary key → response |

অনুশীলনের জন্য একবার কোড না দেখে বলুন, “CR code বানাল, Student আবেদন করল, তারপর?” এরপর dashboard-এর একটি item, একটি ভুল field এবং একটি 409 response বাস্তবে ধরে ব্যাখ্যা করুন।
