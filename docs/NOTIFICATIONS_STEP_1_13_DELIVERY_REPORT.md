# Delivery Report — Step 1.13 Basic Notification System, ported Python → Dart/Flutter

## Honest status
* **Written, not compiled/executed here.** The build sandbox has no Dart/Flutter SDK and no network, so `dart analyze`, `dart test`,
  `flutter analyze`, `flutter test` and the APK build have **not been run**. Syntax was only checked structurally (balanced brackets,
  imports, test count = 42 = Python's 42). Expect the first GitHub Actions run to be the real verification; small compile
  fixes may be needed. The Python original was tested (42 tests passing) — this port mirrors it line by line.
* Real push (FCM/APNs) remains **not implemented / not tested**, exactly as in the Python version.

## Layout
    server/lib/src/db.dart        schema (copied verbatim from Python by script) + connect/tx/fetch helpers
    server/lib/src/timeutil.dart  UTC storage, Asia/Dhaka / tournament timezone (package:timezone, DST-correct)
    server/lib/src/service.dart   preferences, outbox events, tomorrow job, fan-out, inbox, devices, push dispatch
    server/lib/src/api.dart       HTTP API (dart:io), auth, rate limit, body limit      server/lib/src/worker.dart  runOnce/loop
    server/lib/src/fixtures.dart  row helpers for tests/seed                          server/bin/{api,worker,seed}.dart
    server/test/notifications_test.dart   all 42 tests
    app/lib/…                     Flutter Notification Center (replaces static/index.html) + HttpNotificationsApi
    app/test/widget_test.dart     10 widget/unit tests
    .github/workflows/ci.yml      analyze + test (server and app) + release APK artifact

## Parity with the Python version (nothing dropped)
| Python | Dart |
|---|---|
| 11 tables, indexes, CHECKs, UNIQUEs | `db.dart` `schema` (generated from the original text) |
| `get/update_preferences` (partial, validated, defaults ON) | `getPreferences` / `updatePreferences` |
| `_emit`, `change_tournament_status` (transitions, reopen versions), `set_match_schedule`, `set_match_status` | `emitEvent`, `changeTournamentStatus`, `setMatchSchedule`, `setMatchStatus` |
| `run_tomorrow_job` (tz, 18:00 gate, 72 h window, idempotent) | `runTomorrowJob` |
| `identify_category`, `_build`, `resolve_recipients`, `_fanout`, `process_pending_events` (claim, retry ×5, dead) | `identifyCategory`, `buildNotification`, `resolveRecipients`, `fanoutEvent`, `processPendingEvents` |
| list (limit≤50, cursor, unread, group, type), unread count, read/unread/read-all/delete | `listNotifications`, `unreadCount`, `markRead/Unread/AllRead`, `deleteNotification` |
| devices (limit 10, re-assign), `PushProvider`, `dispatch_push` (backoff, invalid-token deactivation) | `registerDevice`, `unregisterDevice`, `PushProvider`, `dispatchPush` |
| WSGI app: Bearer auth, 429 limiter, 16 KB limit, generic 500, 12 routes | `ApiApp.handle` + `serve` |
| `worker.run_once/loop/--once`, `seed.py`, `fixtures.py` | `runOnce/loop`, `bin/worker.dart`, `bin/seed.dart`, `fixtures.dart` |
| `static/index.html` | Flutter: tabs All/Tournaments/Registration/Matches/Unread, Today/Yesterday/Earlier (Asia/Dhaka), cards (icon, title, NEW pill, category·time, image, message, action button, read/unread, delete), tap-to-open, mark all, Load more, loading/error+retry/empty states, bell badge (99+), settings with 5 switches + "Saved ✓", 20 s unread polling, snackbar toasts, accessibility labels |
| 42 Python tests | 42 Dart tests (same scenarios; incl. 4 concurrent workers via isolates, DB-failure retry via trigger, DST, 20 000-user fan-out) |

## Intentional differences
1. `PushProvider.send` and `dispatchPush`/`runOnce` are `async` (real FCM needs HTTP). Behaviour is the same.
2. The server no longer serves an HTML page at `/` (returns a small JSON ping); the Flutter app is the UI. The `#token=` link became a
   Connect screen / `--dart-define=BSP_TOKEN`.
3. Query strings are URL-decoded; a non-numeric `cursor` or a non-object JSON body now returns 422 (Python returned 500 for the former).
4. Tests that monkey-patched `_fanout` now inject the failure with a SQLite trigger (Dart has no monkey-patching); `_emit/_fanout` are public
   (`emitEvent`, `fanoutEvent`) because Dart privacy is per library.
5. Dev in-process worker runs in its own isolate (own SQLite connection) instead of a thread.

## Known limitations (unchanged)
SQLite single-writer; in-memory rate limiter; simple bearer auth; UI polls (no live push); action buttons call `onNavigate` (no
tournament/match screens exist here); English only; FCM/APNs not built.
