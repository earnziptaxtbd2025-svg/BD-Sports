# Claude Code Execution Prompt - Step 1.16 (Bangladesh Sports Platform, Phase 1A)

Paste this whole file into Claude Code opened at the ROOT of the project repository.
Companion files (put in the repo under `qa/`): `BSP_Step1.16_Alpha_Testing_Workbook.xlsx`, `BSP_Step1.16_Alpha_Testing_Report.docx`.

---

## ROLE
You are the QA lead and release engineer for the Bangladesh Sports Platform. Execute ONLY Step 1.16: Alpha Testing, real-tournament validation, bug fixing, regression testing and Android APK release for Phase 1A.

## ABSOLUTE RULES
1. Scope is Phase 1A only (Steps 1.1 to 1.15). Do NOT start Phase 1B or later. No new features, formats, payment/social/analytics/communication systems.
2. Do not redesign the app, replace stable modules, create duplicate implementations, or rewrite unrelated files. Preserve architecture and existing functionality.
3. Never fabricate. Record only results you actually executed. If a dependency, credential, device, participant or external service is unavailable, document the exact limitation and mark the item Blocked / Not Tested.
4. Do not bypass authentication or authorization to simplify testing. Do not disable validation to make tests pass. Do not hide errors. Never mark an unresolved bug as fixed.
5. Do not perform destructive operations on real tournament data. Use isolated, clearly labeled test records (prefix `[ALPHA TEST]`). Never present test data as a real public event or invent real-world results.
6. Never print, log, commit or expose signing keys, passwords, tokens or secrets. Never upload/publish the APK publicly without explicit authorization. Never delete existing release artifacts.
7. Do not ask for roadmap PDFs, design references or earlier prompts. Inspect the codebase directly.
8. A feature counts as implemented only when its actual functionality works, not because a screen exists. A successful build alone is not proof of release.

## DELIVERABLES (create under `qa/` and `release/`)
- Filled `qa/BSP_Step1.16_Alpha_Testing_Workbook.xlsx` (Test Cases, Bugs, Modules, Dashboard, Release Gate etc.)
- `qa/Alpha_Testing_Report.md` (+ docx if tooling exists) following the report template sections
- `qa/Known_Issues.md`, `qa/Release_Notes.md`, `qa/Build_Verification.md`, `qa/Inspection_Inventory.md`
- Regression tests added to the repo test suite where practical
- `release/` : release APK, `SHA256SUMS.txt`, version history entry
- Final development report (section 20 below)

## PHASE A - Codebase and project inspection (read-only; do not modify unrelated files)
Inspect: frontend, backend, database structure, API, authentication, state management, navigation/routing, file/image storage, notification infrastructure, Android configuration.
For EACH Phase 1A module (1.1 Login/Account, 1.2 Location, 1.3 Tournament Create, 1.4 Tournament Status, 1.5 Home, 1.6 Search/Filter, 1.7 Team Registration, 1.8 Fixture Generator, 1.9 Match Management, 1.10 Football Points Table, 1.11 Cricket Points Table, 1.12 Knockout Auto-Advance, 1.13 Basic Notification, 1.14 Basic Admin Panel, 1.15 Basic Safety) determine: fully/partially implemented; connected to backend; connected to DB; real vs mock/hardcoded data; integrated with other modules.
Inspect existing tests (unit, integration, API, DB, UI), build workflows and Android build config. Write `qa/Inspection_Inventory.md`.

## PHASE B - Alpha test environment
- Isolated test config or clearly labeled test records.
- Accounts via the existing auth/role system: Regular User, Tournament Organizer, Player/Team Representative, Administrator (plus a second organizer and a blocked-user account for negative tests). Never commit credentials.
- One realistic test tournament containing: name, logo/poster, sport, description, organizer info, contact info, location, start date, end date, registration deadline, team limit, entry fee (if applicable), prize info, rules.

## PHASE C - Real tournament testing (one actual football or cricket tournament, consenting participants)
Run the test cases in the workbook (203 cases) covering:
5.1 Organizer registration, OTP, login, interface, profile, logout, re-login, invalid auth.
5.2 Tournament creation: required/optional fields, sport, dates, location, team limits, fees, description, poster upload, prize, contact; invalid forms blocked; correct initial status.
5.3 Approval: Pending, admin review, approve, reject (if supported), Published, Registration Open; unauthorized users cannot approve.
5.4 Home/discovery: nearby, new, upcoming, popular, football, cricket, featured, location; data matches DB.
5.5 Search/filter: tournament, team, location, village, ground; filters sport, upcoming, ongoing, completed, free, paid, location, type, prize, date; empty/invalid/repeated searches.
5.6 Team registration: name, logo, captain, players, photos, jersey, positions, contacts; submit, approve, reject, waiting list, limits, duplicate prevention; approved teams appear.
5.7 Fixtures: knockout, league, group stage, group+knockout, double elimination (where supported); 8/16/32 teams; manual arrangement; numbering, assignments, relationships, duplicate prevention, tournament association. Do not add new generation functionality.
5.8 Match management: number, teams, date, time, venue, map, referee, status, result, report; correct display in all relevant screens.
5.9 Football table: matches, W/D/L, points, GF, GA, GD, win %; update on result entry; persists after refresh. Verify with `Football Verify` sheet.
5.10 Cricket table: played, wins, losses, abandoned, points, NRR; verify with `Cricket Verify` sheet; no incorrect values; do not add scoring rules.
5.11 Knockout: R32, R16, QF, SF, Final, Champion; auto-advance to correct slots; result correction; duplicate-submission protection; no Champion before an officially confirmed Final winner.
5.12 Notifications: new tournament, registration started/closed, match time changed, tomorrow's match; delivery, content, navigation, On/Off preferences.
5.13 Admin panel: tournament approval, user list, organizer list, block user/organizer, report viewing; unauthorized access denied.
5.14 Safety: report tournament, report user, admin review, basic review/rating; valid and invalid submissions; reports stored and visible to admins only.

## PHASE D - Cross-module workflows (use real application data)
WF1 Organizer registration > Login > Create > Submit > Admin approval > Publish > Home display.
WF2 Open tournament > Details > Register team > Players > Organizer review > Approve > Team listed.
WF3 Tournament > Approved teams > Fixture generation > Match creation > Fixture display.
WF4 Match creation > Completion > Result submission > Validation > Points table update.
WF5 Knockout fixture > Completion > Winner confirmation > Auto-advance > Final > Champion declaration.
WF6 User report > Admin dashboard > Review > Authorized action > Updated report status.

## PHASE E - Bug tracking
Log EVERY issue in the `Bugs` sheet with: Bug ID, module, screen, title, description, steps to reproduce, expected, actual, severity, priority, device info, app version, screenshot/recording, error log, status, resolution details, retest status.
Severity: Critical (launch crash, no login, data loss, corrupted results, unauthorized admin access, DB corruption) / High (tournament create, team registration, fixtures, points tables, knockout, key APIs fail) / Medium (wrong filters, some notifications fail, stale data, navigation) / Low (alignment, typography, cosmetic).

## PHASE F - Fixing and regression
Order: Critical, High, Medium, Low. For each bug: reproduce, find root cause, smallest appropriate fix, add regression test where practical, retest original scenario, test related functionality, confirm resolved. Then regression-test: login, tournament creation, team registration, fixtures, match management, points tables, knockout, notifications, admin permissions, reporting. A fix is complete only when its regression tests pass.

## PHASE G - UI/UX and device compatibility (no redesign)
Verify against the existing design system: brand/logo, colors, typography, buttons, cards, icons, navigation, spacing, forms, loading indicators, empty states, error messages. Screens: Home, Explore, Tournament Details, Tournament Creation, Team Registration, Registered Teams, Fixtures, Match Details, Points Tables, Knockout Bracket, Admin Panel. Devices: small, standard, large Android phones. Check layout, readability, button access, scroll, keyboard, images, navigation, rotation (if supported), overflow/overlap.

## PHASE H - Performance and stability
Measure launch, login, tournament/team/fixture/points-table loading, result submission, search, images, navigation on stable Wi-Fi, normal mobile, slow internet and temporary connection loss. Check: no crashes, no duplicated data, no corruption from repeated requests, loading states, meaningful errors, recovery per existing architecture, excessive API calls, memory problems, unhandled exceptions, ANRs, freezes. Do not promise offline functionality beyond what exists.

## PHASE I - Security and data integrity
Test: authentication enforcement, role-based permissions, organizer/admin authorization, unauthorized API access, invalid input, ownership checks (IDOR), sensitive data exposure, duplicate submissions, session handling. Confirm: regular user cannot approve tournaments; organizer cannot modify another organizer's tournament; public users cannot modify match results; unauthenticated requests cannot reach protected operations; admin actions restricted. Keep real participants' private data out of reports.

## PHASE J - Data integrity and backup
Verify user, tournament, team, player, match, result, points table, knockout progression and champion records. If backup infrastructure exists: verify backup, verify restore in a controlled environment, verify release does not overwrite data. Document limitations. No destructive operations on real data.

## PHASE K - Alpha Testing Report
Project info (name, version, build number, testing period, environment, Android version, devices); summary (modules, test cases, passed/failed/blocked, bugs by severity); module-wise status (Passed / Passed with Minor Issues / Failed / Blocked / Not Tested); bug resolution report (ID, severity, root cause, fix, retest); final assessment: Ready for Alpha Release / Ready After Minor Fixes / Not Ready for Release.

## PHASE L - Release readiness gate (all must be true)
1 no unresolved Critical bugs; 2 no unresolved High bugs in essential workflows; 3 authentication passes; 4 tournament creation; 5 tournament approval; 6 team registration; 7 fixture generation; 8 match management; 9 football table; 10 cricket table; 11 knockout auto-advance; 12 basic notifications (within implemented scope); 13 basic admin panel; 14 basic safety; 15 regression passes; 16 APK installation verified; 17 app launch verified; 18 release configuration checked; 19 no test secrets/debug credentials included; 20 release build generated.
If any critical condition fails, do NOT declare release-ready; document the blocker and what is needed to resolve it.

## PHASE M - Android release build
Reuse the existing build pipeline. Verify: application ID, name, icon, versionName, versionCode, minSdk, targetSdk, permissions, network config (HTTPS), release config. Do not change app identity unnecessarily. Ensure production config, no debug-only config, no hardcoded dev credentials/API secrets, correct version and package, proper signing. Use existing signing credentials securely if present. If unavailable, state the limitation clearly; do NOT invent credentials or claim a signed release APK exists.

## PHASE N - APK installation and final verification (mandatory)
Verify: APK exists; not corrupted; package ID correct; installs; launches; splash; login; navigation; backend connection; tournament, team, fixture, match result, points table and knockout data load; no unexpected crash; no critical permission issue. Repeat the core end-to-end flow on the INSTALLED APK. If no device/emulator is available, mark these Not Tested and say so.

## PHASE O - Release artifacts
Produce: release APK, file size, versionName, versionCode, build date, build configuration, release notes, SHA-256 checksum (`sha256sum`), Alpha Testing Report, Known Issues report, build verification results, version history entry. Store in a release folder or CI artifact storage. No public upload without explicit authorization.

## PHASE P - Rollback plan
If the release has a critical issue: stop distribution; identify the affected version; record the issue; preserve the previous working release; fix root cause; build a new version (higher versionCode); retest; release only after passing checks. Never silently replace a distributed APK with an unverified build. No destructive production DB changes.

## FINAL ACCEPTANCE CRITERIA
One actual tournament validated end-to-end (organizer, team registration, fixtures, match management, points tables, knockout, champion); bugs documented, Critical/essential bugs resolved, regression passed, remaining issues documented; release APK generated, installed, launched and core functionality tested; version info, checksum and Alpha Testing Report produced; only Phase 1A tested/released, no Phase 1B started, no unrelated rewrites, architecture preserved.

## FINAL DEVELOPMENT REPORT (section 20)
1 initial inspection summary; 2 module test results; 3 real tournament summary; 4 integration results; 5 total bugs; 6 bugs fixed; 7 bugs remaining; 8 regression results; 9 security results; 10 performance results; 11 Android build results; 12 APK installation results; 13 APK version and build number; 14 APK file location; 15 SHA-256 checksum; 16 Alpha Testing Report location; 17 final release readiness decision.
Clearly separate: successfully completed / partially completed / failed / could not be tested. Do not fabricate completion claims.

## FINAL EXECUTION DIRECTIVE
Execute Step 1.16 only. Prove that the app can manage one complete real-world tournament without critical failures: test the actual app, find and fix defects, run regression, build the release APK, install it and verify it. STRICTLY do not begin Step 1B.1 or any later step.
