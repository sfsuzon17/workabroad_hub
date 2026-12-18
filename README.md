# WorkAbroad Hub

**Live demo:** https://workabroad-hub-e1fee.web.app

A Flutter web app that connects international students in South Korea with employers offering part-time work. Capstone project, version 4.0.0.

## Tech stack

- **Frontend:** Flutter (web) 3.47 / Dart 3.13, English and Korean, light and dark mode
- **Backend:** Firebase Authentication (email and Google), Cloud Firestore, Firebase Hosting, App Check (reCAPTCHA)
- **AI:** Firebase AI Logic (Gemini Developer API) for chat translation
- **Maps:** flutter_map + OpenStreetMap (no API key needed)
- Runs entirely on the free Firebase **Spark** plan

## Quick start

```bash
git clone https://github.com/sfsuzon17/workabroad_hub.git
cd workabroad_hub
flutter pub get
flutter test
flutter run -d chrome
```

To deploy your own copy: `flutter build web --release` then `firebase deploy`. The Firebase web config in `lib/firebase_options.dart` is public client config, not a secret; access is protected by `firestore.rules` and App Check.

---

## Project details

A Flutter web app that connects international students in South Korea with employers offering part-time work. Everything runs on the free Firebase **Spark** plan: Auth, Firestore and Hosting.

There are three parts on one Firebase backend:

- **Public site.** Visitors can use the animated homepage, job search with a list or map view, job details, About and FAQ pages, and open shared job links.
- **Student (Employee).** The signed-in homepage shows activity cards. Students can also:
  - edit their profile, including visa details;
  - apply to jobs, answering screening questions;
  - track applications, withdraw an application, see interview times, chat with employers and keep private notes;
  - use saved jobs, job comparison and recommended jobs;
  - use the **Visa Hours Checker** and **Work Tracker**;
  - get notifications and change settings.
- **Employer.** A portal with a dashboard showing a weekly chart and activity. Employers can also:
  - post jobs with a 5-step form that includes screening questions, a map pin and a minimum-wage check;
  - manage their jobs: repost, post a similar job, and have a job close itself automatically when all vacancies are filled;
  - review applicants: star ratings, tags, CSV export, interviews, chat and message templates;
  - edit the company profile, and use notifications and settings.
- **Site owner (optional).** An **Admin panel** with statistics, the "Contact us" chats and contact-form messages, job reports, a switch to verify employers, and the contact details shown on the About page.

The app is in English and Korean, has light and dark mode, and works on desktop, tablet and mobile. You can sign in with email or Google.

---

## 1. Run it (Windows + VS Code)

```powershell
cd C:\Capstone_Project\workabroad_hub
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

Deploy:

```powershell
firebase deploy --only firestore:rules      # REQUIRED for version 3 (chat, interviews, reports …)
flutter build web --release
firebase deploy --only hosting
```

New packages in version 3:
- `flutter_map` and `latlong2`: OpenStreetMap maps, with **no API key and no billing**.
- `web`: CSV download in the browser.

## What's new in version 4

- **Employer dashboard fix.** The dashboard no longer stays on "loading" after login.
- **Messages page.** Chats have moved out of notifications into their own **Messages** page: the sidebar for employers and the header icon for students. Each message shows a tick: ✓ sent, ✓✓ delivered, blue ✓✓ seen. You can delete a message **for me** or **for everyone** (your own messages only).
- **AI translation in chat.** Translate any message, translate your own message before sending, or turn on auto-translate. This uses Firebase AI Logic (Gemini), which has a free tier on Spark.
- **Contact us.** A "Contact us" button on every page. Logged-in users chat live with the site owner. Visitors who are not logged in fill in a short form. Everything appears in the Admin panel.
- **About page contact details** (name, phone, email, address, office hours). The owner edits these in the Admin panel → Contact info.
- **Company contact number** on job posts, shown on the job page as a tap-to-call link.
- **Remove photo / Remove logo** buttons.

## 2. One-time Firebase setup

### AI translation (Firebase AI Logic, free)
1. Firebase Console → **AI Services → AI Logic → Get started**.
2. Choose **Gemini Developer API** (not Vertex AI, which needs Blaze) → Enable.
3. Run `flutter pub get` once. If it fails, run `flutter pub add firebase_ai`.
Until this is done, the translate buttons show "AI translation is not turned on for this website yet." The free tier has a per-minute limit. If it is reached, users see "Too many translations right now". The model name is `kTranslationModel` in `lib/core/app_config.dart`.

### Firestore rules
Deploy `firestore.rules` (see above). **Version 4 changes the rules again** (message delete, delivered ticks, Contact us, About contact info): run `firebase deploy --only firestore:rules`. Without the new rules, these actions fail with "permission denied": chat, interviews, withdrawing, reports, private notes, the work tracker and applicant ratings.

### Google sign-in (free)
1. Firebase Console → **Authentication → Sign-in method → Add new provider → Google** → Enable → choose a support email → Save.
2. **Authentication → Settings → Authorized domains** must include `workabroad-hub-e1fee.web.app` and `localhost`. Both are usually there already.

### App Check (free, needed for AI translation from 21 Jan 2027)
Firebase will only accept AI translation requests that pass App Check.
- The site key is `kRecaptchaSiteKey` in `lib/core/app_config.dart` (a public key, safe to commit). It was created at google.com/recaptcha (Fraud Defense, free up to 10,000 checks a month, no credit card) for `workabroad-hub-e1fee.web.app` and `workabroad-hub-e1fee.firebaseapp.com`.
- Firebase Console → **App Check → Apps → workabroad_hub (web)** is registered with **Fraud Defense** and that site key.
- **Testing on localhost (`flutter run -d chrome`)**: the app prints `AppCheck debug token: "…"` in the browser console. Add it once in Firebase Console → App Check → Apps → ⋮ next to the web app → **Manage debug tokens**. Keep this token private.
- Do not press **Enforce** for Firestore or Authentication unless you have tested it; AI Logic is enforced automatically from 21 Jan 2027.

### Site owner (optional)
1. Find your user ID: Firebase Console → Authentication → Users → copy the *User UID*.
2. Firestore → **Start collection** `owners` → Document ID = your UID → add any field (for example `name: "me"`) → Save.
3. Log in again. **"Admin panel"** appears in the menu and in Settings.
4. Open Admin panel → **Contact info** and fill in the details for the About page.

### Storage (optional, Blaze plan only)
Profile photos and logos are stored in Firestore as small images, so Storage is not needed. If you upgrade to Blaze later, set `kStorageEnabled` to `true` in `lib/core/app_config.dart` and run `firebase deploy --only storage`. Résumé PDF upload then reappears.

## 3. Facts used in the app (update yearly)

| What | Value | Where in code |
|---|---|---|
| Minimum wage | ₩10,320/h (2026), ₩10,700/h (from 1 Jan 2027) | `lib/core/work_rules.dart` → `kMinimumWageByYear` |
| Visa weekly hour limits | HiKorea guidance, 9 Jul 2026: D-4 10/20/25 h; D-2 associate and bachelor 10/25/30 h (TOPIK 3, or 4 for years 3–4); D-2 master's/doctoral 15/30/35 h | `VisaProgram.all` in the same file |

Each limit is shown as "standard not met / met / extra hours". The Firestore rules also reject new jobs paying less than ₩10,320. The app itself checks against the 2027 rate for jobs that start in 2027.

## 4. Data model (additions in version 3)

| Path | New fields |
|---|---|
| `jobs/{id}` | `questions` (≤3), `lat`, `lng`, `closedReason` |
| `applications/{studentUid}_{jobId}` | `answers`, `profileCompleteness`, `interview {at, mode, place, note}`, `lastMessageAt/By/Text`, `studentReadAt`, `employerReadAt`, status `Withdrawn` |
| `applications/{id}/messages/{id}` | `senderId`, `senderRole`, `text`, `createdAt` |
| `users/{uid}` | `visaProgram`, `topikLevel`, `visaPreferential`, `signInMethod` |
| `users/{uid}/appNotes/{applicationId}` | private notes |
| `users/{uid}/shifts/{id}` | `date`, `hours`, `wage`, `workplace`, `note` |
| `employers/{uid}` | `templates` (message templates) |
| `employers/{uid}/applicantMeta/{applicationId}` | `stars`, `tags` (private) |
| `reports/{id}` | job reports (readable only by the owner) |
| `owners/{uid}`, `verifiedEmployers/{uid}` | site owner and verified employers |
| *v4* `jobs/{id}` | `contactPhone` |
| *v4* `applications/{id}` | `studentDeliveredAt`, `employerDeliveredAt` |
| *v4* `applications/{id}/messages/{id}` | `deletedFor` (list of uids), `deletedForEveryone`, `deletedAt` |
| *v4* `supportThreads/{uid}` (+ `messages`) | Contact us chat with the owner |
| *v4* `contactMessages/{id}` | contact form from visitors who are not logged in |
| *v4* `config/site` | `contactName`, `contactPhone`, `contactEmail`, `contactAddress`, `contactHours` |

All new fields are optional, so old documents still load. **No composite indexes are needed.**

## 5. Project layout (new files)

```
lib/core/work_rules.dart          minimum wage, visa limits, hour estimates (unit-tested)
lib/core/app_strings_ko2.dart     Korean text for version 3
lib/services/auth_service.dart    Google sign-in
lib/services/recent_jobs.dart     recently viewed jobs (this device)
lib/services/verified_employers.dart
lib/services/download/            browser CSV download
lib/widgets/fx.dart               animations: gradient hero, scroll reveal, shimmer, gradient buttons, stars
lib/widgets/map_widgets.dart      OpenStreetMap job map, location picker
lib/widgets/chat_view.dart        application chat
lib/widgets/onboarding.dart       first-time tour
lib/widgets/verify_email_banner.dart
lib/core/app_strings_ko3.dart     Korean text for version 4
lib/services/translation_service.dart   AI chat translation (Firebase AI Logic)
lib/services/support_service.dart       Contact us chat, contact form, site info
lib/widgets/support_chat.dart     Contact us button, chat panel, visitor form
lib/pages/messages_page.dart      Messages inbox (students and employers)
lib/pages/visa_checker_page.dart, work_tracker_page.dart, faq_page.dart,
          compare_jobs.dart, owner_analytics_page.dart
```

See **TESTING.md** for the step-by-step test checklist.
