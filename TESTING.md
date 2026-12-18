# WorkAbroad Hub — Test report and manual test script

## A. What was and wasn't run

This build was written in an environment **without a Flutter SDK**, so none of the following could be run there:

| Check | Status |
|---|---|
| `flutter pub get` | Not run. Run it on your PC. Version 3 adds `flutter_map`, `latlong2` and `web`. |
| `flutter analyze` | Not run. A custom script checked imports, packages and bracket balance, and member names were cross-checked. That is **not** a substitute for the analyzer. |
| `flutter test` | Not run. The tests are written: `test/job_logic_test.dart` and `test/localization_test.dart`. |
| Browser / Firebase testing | Not run. Nothing below is marked as verified. |

If `flutter analyze` or `flutter test` reports errors, paste the output back and they will be fixed.

## B. Manual test script

Use two browsers, or one normal window and one incognito window: one for the **Employer**, one for the **Employee**.

### 1. Public site (signed out)
- [ ] The homepage loads with the hero image, category cards and "Latest part-time jobs".
- [ ] Click **Search** with every field empty. A red message appears and the page does not change.
- [ ] Type "Busan" in the location field and search. Find Jobs opens with the location filled in.
- [ ] Click a category card. Find Jobs opens filtered to that category. **Clear filters** resets everything.
- [ ] Open a job and click **Apply**. You see "Please log in first to apply for this job.", and **Login** opens the account chooser.
- [ ] Click **Cancel** in job details. It closes and nothing is sent.
- [ ] The **About** page opens from the header.

### 2. Employer
- [ ] Sign Up → Employer. Create the account. You land in the Employer Portal.
- [ ] The dashboard shows 0 for every number and a "Post a Job" prompt.
- [ ] **Company Profile** → Edit → upload a logo, fill in the details → Save. The name and logo appear in the top bar.
- [ ] **Post a Job.** Clicking Next with empty fields shows errors. Fill in all 5 steps; the live preview and the completion % update as you type.
- [ ] **Publish.** A success message appears only after the save finishes. The job shows on the public homepage straight away.
- [ ] **My Jobs:** search, the category and status filters and sorting all work.
- [ ] **Pause** the job. It disappears from the public homepage. **Activate** it and it comes back.
- [ ] **Edit** the job, change the title and save. The new title shows publicly.

### 3. Employee (student)
- [ ] Sign Up → Employee. You land on the **signed-in homepage** (not a dashboard), and the header shows your avatar and name.
- [ ] The avatar menu opens My Profile, Applications, Saved Jobs, Recommended Jobs, Notifications and Settings.
- [ ] **My Profile:** upload a photo (the header updates), fill in the fields, upload a PDF résumé, and Save. Reload the page; the data is still there.
- [ ] **Recommended Jobs:** with the profile incomplete, it lists the missing fields. Once complete, each job shows a % and a "Why this matches" list.
- [ ] Bookmark a job. It appears in **Saved Jobs**, and the bookmark icon is filled everywhere.
- [ ] **Apply** → confirm. The button changes to "Applied · Pending".
- [ ] Apply to the same job again: this isn't possible (the button is disabled, and the server also rejects it).

### 4. Status workflow
- [ ] Employer → **Applicants** shows the student with their photo, university and skills, plus a résumé link.
- [ ] Mark Under Review, then Shortlist, then Accept (Accept asks for confirmation).
- [ ] The student's **Applications** page updates live, the bell shows an unread count, and the notification opens Applications.
- [ ] The employer's bell shows "New application received".

### 5. Global
- [ ] Switch the language to 한국어 in the header. All UI text changes, but job titles and descriptions stay as written.
- [ ] Settings shows the same language. Switching there also updates the header.
- [ ] Turn on dark mode. Check every screen in the lists above, including dialogs, the sidebar and forms.
- [ ] Reload the browser. The language and theme are kept.
- [ ] Resize to phone width. The header menu becomes compact, the employer sidebar becomes a drawer, and nothing overflows.
- [ ] Log out (asks for confirmation). You return to the public homepage, and the back button can't reach the portal.
- [ ] Log in as an employer through **Employee login**. You are refused with a message, and the reverse also happens.

### 6. Security rules (Firebase console Rules Playground or Emulator)
- [ ] Signed out: reading an active job is allowed. Reading a paused job is denied.
- [ ] Student A cannot read `users/{studentB}` or student B's applications.
- [ ] An employer cannot update another employer's job.
- [ ] A student cannot create `applications/{otherUid}_{jobId}`, and cannot overwrite an existing application.

## C. Functionality audit (code-level)

Every status below is **"Not verified"** until the checks above are run.

| Area | Before | Now |
|---|---|---|
| Job-seeker login destination | Went to `DashboardScreen` | Goes to the signed-in homepage. `DashboardScreen` was removed. |
| Dark mode | Did not apply (153 hard-coded colours) | Central theme. Three brand-gradient colours remain on purpose. |
| Korean | Selector only | All UI text translated (`app_strings_ko.dart`, about 500 entries) |
| Homepage search | Navigated with empty fields | Requires at least one of keyword, location or category |
| Category counts | Not shown | Real counts of open jobs |
| Apply (first time) | Probably failed: the rules read a missing document | Rules fixed. Duplicates blocked on the server. |
| Saved jobs | In Firestore, but a static cache class | Live, shared state. Closed jobs are marked. |
| Recommendations | Partial score; skills couldn't be scored | Deterministic, explainable, unit-tested |
| Student settings | 5 switches that did nothing | Removed. One real in-app alert switch added, plus a password change. |
| Employer portal | Basic AppBar screens | Sidebar portal: dashboard, 5-step wizard, job management, applicants, profile |
| Expired jobs | Never shown | Worked out from the deadline and shown to employers |
| Company name/logo on jobs | Copied once | Updated on all the employer's jobs when the profile is saved |
| Password reset | Missing | "Forgot password?" sends a reset email |

## D. Version 3 checklist

Run `firebase deploy --only firestore:rules` first.

### Sign-in
- [ ] Sign Up → Employee → **Continue with Google**. A new account is created, and you land on the signed-in homepage.
- [ ] Log out. Log in → **Employer** → Continue with Google using the same Google account. You are refused with a message, because the account is an Employee account.
- [ ] Register with email. A verification email arrives, and a yellow banner appears on the homepage. Click the link in the email, then press "I've verified". The banner disappears.
- [ ] Settings for a Google account show no "Change password" button.

### Look and feel
- [ ] The homepage hero has a moving colour gradient and rotating category words. The live counts show open jobs and employers.
- [ ] Category cards are coloured. Sections fade in as you scroll. Skeleton cards show while jobs load.
- [ ] Phone width (≈375 px): the header does not overflow, and the theme toggle moves into the menu.

### Employer
- [ ] Post a Job with a wage below ₩10,320 (or ₩10,700 if the start date is in 2027). It is blocked with a message.
- [ ] Add 2 screening questions and **Pin location on map**, then publish.
- [ ] My Jobs → **Post similar job** opens a copy with empty dates. **Repost** appears for closed or expired jobs.
- [ ] Set Vacancies to 1. Accepting one applicant closes the job automatically, and a message says so.
- [ ] Applicants: star rating, tags, sort by rating, **Export CSV** (a file downloads in the browser).
- [ ] **Schedule interview** → the student gets a notification and an "Upcoming interviews" card.
- [ ] Accept: the message template dialog appears, the message is sent in chat, and "Save as my template" keeps your text.
- [ ] Dashboard shows the "Applications per week" bar chart.

### Student
- [ ] Apply to the job with questions. Answers are required and appear for the employer.
- [ ] Find Jobs → **Map** shows the pinned job. Tapping the pin opens it.
- [ ] Job details: Share copies a `?job=` link that opens the job when pasted in a new tab. Similar jobs and Report also work.
- [ ] Applications: **Messages** (chat both ways, with unread dots), **Add note** (private), **Withdraw** (the employer is notified, and the application is locked).
- [ ] Saved Jobs: tick 2–3 jobs → **Compare** shows a side-by-side table.
- [ ] Profile → Visa details → **Visa Hours Checker** shows your limit and checks saved and applied jobs.
- [ ] **Work Tracker**: add shifts. The weekly and monthly totals and the visa warning update.
- [ ] Recently viewed jobs appear on the homepage.
- [ ] FAQ: search works in English and Korean.

### Owner (optional)
- [ ] Add `owners/{yourUid}` in Firestore → Site analytics shows the counts. Reports can be resolved. Verifying an employer shows a ✓ badge on their jobs.
