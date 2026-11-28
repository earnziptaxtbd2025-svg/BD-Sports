# Bangladesh Sports Platform — Step 1.13 Basic Notification System (Dart / Flutter)

Full Dart port of the original Python implementation. Nothing was dropped: every endpoint, event type, rule, test
and UI feature of the Python version exists here (see the parity table in `DELIVERY_REPORT.md`).

    server/   pure Dart backend  (dart:io HTTP + SQLite via package:sqlite3)   → `dart test` (42 tests)
    app/      Flutter app        (Notification Center UI + API client)         → `flutter test`
    .github/workflows/ci.yml     GitHub Actions: analyze + test both, build a release APK

## Run the server
    cd server
    dart pub get
    dart test                                              # 42 tests
    dart run bin/seed.dart --db bsp.db                     # sample data; prints a sign-in token
    dart run bin/api.dart  --db bsp.db --port 8000         # API (+ dev in-process worker in its own isolate)
    dart run bin/worker.dart --db bsp.db                   # production: separate worker  (cron: add --once)

`package:sqlite3` needs the system SQLite library (`sudo apt install libsqlite3-dev` on Debian/Ubuntu; built in on macOS).

## Run the app
    cd app
    flutter create . --platforms=android,ios     # once: generates the platform runners (not stored in git)
    flutter run --dart-define=BSP_API_BASE=http://10.0.2.2:8000 --dart-define=BSP_TOKEN=<token from seed>
Without `BSP_TOKEN` the app shows a Connect screen (API address + token, remembered on the device).
`10.0.2.2` is the Android emulator's alias for your computer; use your real https URL for release builds.

### Embed in your existing Flutter app
    final api = HttpNotificationsApi(baseUrl: 'https://api.example.com', token: userToken);
    NotificationsPage(controller: NotificationsController(api),
                      onNavigate: (actionType, target) => router.go(target));   // /tournaments/5, /matches/9 …

## GitHub Actions
Push the folder to GitHub; `.github/workflows/ci.yml` runs automatically. The APK is attached to the run as the
`bsp-notifications-apk` artifact. Set repository variable `BSP_API_BASE` to your API address.

## Architecture (unchanged from the Python version)
* **Outbox events**: `changeTournamentStatus` / `setMatchSchedule` record a row in `notification_events` *inside the same
  transaction* as the state change, keyed `UNIQUE(event_type, reference, version)`. Versions: `reg_open_seq`/`reg_close_seq`
  (reopen = new version), `schedule_version`, tomorrow = local date.
* **Worker** claims events, fans out in 1000-user batches (one short tx each) with `UNIQUE(user_id, event_id)` +
  `INSERT OR IGNORE` ⇒ retries/repeats never duplicate. Failed events retry (5×).
* **Tomorrow job** (`runTomorrowJob`): tournament timezone (default Asia/Dhaka), only `scheduled` matches with valid dates,
  from 18:00 local; idempotent; re-validated at fan-out time.
* **Push**: optional. `push_deliveries` is only filled when a *configured* `PushProvider` is passed to the worker.
  Failures never touch in-app rows; exponential backoff; invalid tokens are deactivated.

## Preferences / targeting
Defaults: all five categories ON (no row = defaults). Partial `PUT` updates only the keys sent.
New tournament & registration started: users in the tournament area (or users/tournaments with no area), excluding the organizer.
Registration closed: members/captains of teams in the tournament. Schedule change & tomorrow: members/captains of the two teams.

## API (Bearer token; all responses `{ok,data}` / `{ok:false,error:{code,message}}`)
GET /api/notifications?limit&cursor&unread=1&group=tournaments|registration|matches&type= · GET /api/notifications/unread-count ·
PATCH …/{id}/read · PATCH …/{id}/unread · PATCH …/read-all · DELETE …/{id} · GET/PUT …/preferences · POST …/devices ·
DELETE …/devices/{token} · PATCH /api/tournaments/{id}/status · PATCH /api/matches/{id}/schedule (organizer/admin only;
the only way events arise). No public endpoint creates notifications (tested → 404).

## Real push (FCM/APNs) — NOT implemented / NOT tested (same as the Python version)
Subclass `PushProvider` (`configured => true`, `Future<void> send(token, payload)`; throw `InvalidToken` / `ProviderUnavailable`)
and pass it to `runOnce` / `loop`. `send` is `async` in Dart, so an HTTP call to FCM fits naturally. Credentials must come from
environment/secret storage — none are included. In the app, obtain the FCM token with `firebase_messaging` (needs your Firebase
project + `google-services.json`) and call `api.registerDevice(token, 'android')`.

## Known limitations
SQLite single-writer (swap `db.dart` for PostgreSQL at scale); in-memory rate limiter is per process; auth is a simple hashed bearer
token (use the project's real auth); UI action buttons call `onNavigate` (or show the target route) because no tournament/match
screens exist in this isolated task; UI is English only.
