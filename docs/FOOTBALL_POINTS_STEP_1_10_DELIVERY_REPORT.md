# Step 1.10 — Football Points Table: Delivery Report (Dart port)

## 1. Implementation summary
Complete Dart port of the Node.js Step 1.10 project. Automatic football standings for league, group-stage and
group+knockout (group tables only) tournaments, recalculated on the trusted backend whenever a result is
submitted, edited or reverted. Public read UI, organizer/admin write API, DB constraints, tests.

## 2. Files (JavaScript original → Dart)
| Original | Dart port |
|---|---|
| `db/schema.sql` | `db/schema.sql` (identical) |
| `src/engine.js` | `lib/src/engine.dart` |
| `src/repository.js` | `lib/src/repository.dart` |
| `src/standingsService.js` | `lib/src/standings_service.dart` |
| `src/resultService.js` | `lib/src/result_service.dart` |
| `src/auth.js` | `lib/src/auth.dart` |
| `src/errors.js` | `lib/src/errors.dart` |
| `src/db.js` | `lib/src/db.dart` (+ `lib/src/paths.dart`) |
| `src/server.js` | `lib/src/server.dart` + `bin/server.dart` |
| `public/index.html` | `web/index.html` |
| `public/points-table.css` | `web/points-table.css` (identical) |
| `public/points-table.js` | `web/points_table.dart` (compiled to `web/points-table.js`) |
| `scripts/build-check.js` | `tool/build_check.dart` |
| `scripts/dev-seed.js` | `tool/dev_seed.dart` |
| `test/engine.test.js`, `service.test.js`, `http.test.js`, `helpers.js` | `test/engine_test.dart`, `service_test.dart`, `http_test.dart`, `helpers.dart` |
| `package.json` | `pubspec.yaml` (+ `analysis_options.yaml`) |
| `README.md`, `.gitignore` | `README.md`, `.gitignore` |

## 3. Database changes
Unchanged: `tournament_standings` (FKs, unique `(tournament_id, COALESCE(group_id,0), team_id)`, rank index, CHECKs for
`MP=W+D+L`, `PTS=3W+D`, `GD=GF-GA`, `WIN% 0..100`), `standings_snapshots`, and the 16 invalidation triggers.
Part A tables exist only as stand-ins for the missing project.

## 4. API endpoints
`GET /api/tournaments/:id/standings[?group=]` (public) · `PUT /api/matches/:id/result` · `DELETE /api/matches/:id/result` ·
`POST /api/tournaments/:id/standings/recalculate` · `GET /api/admin/tournaments/:id/standings/audit` · `GET /api/health`.

## 5. Calculation engine
PTS=3W+D; GD=GF−GA; WIN%=W/MP×100 (1 dp; "0%" if MP=0). Rank PTS→GD→GF; equal teams share a position and are flagged tied.
Counts only completed football matches with valid final integer scores (0–99), both teams approved, unique match id,
and (grouped formats) same-group matches. Full rebuild every time → idempotent.

## 6. UI
Brand header, tournament hero (logo/banner, football badge, status, format), group chips (grouped tournaments only),
scrollable standings table with sticky POS/TEAM, top-3 styling, tie marker, legend, skeleton, empty/error/offline notices with retry,
30 s auto-refresh, team-row link to the existing team page via `TEAM_DETAIL_URL_TEMPLATE`.

## 7. Security
Role + ownership checks before any write; ordinary/anonymous users rejected (403/401); client-sent statistics rejected;
parameterised SQL; body size limit; CSP and nosniff headers; no innerHTML; image URLs restricted to http(s); SQL errors never leaked.

## 8. Tests
49 test cases ported one-to-one (engine 17, service 22, HTTP 10) covering all 10 required cases, ranking/tie,
atomic rollback, tournament isolation, DB integrity, audit, HTTP status codes, ETag, path traversal, DB failure → 503, 128-team performance.

## 9. Verification status — READ THIS
This Dart port was written in an environment **without a Dart SDK and without network access**, so it has
**not been compiled or run yet**. Before relying on it run, in order:
`dart pub get` → `dart analyze` → `dart test` → `dart run tool/build_check.dart`.
Any analyzer/package-version issue found there should be small (most likely candidates: exact `package:web` /
`sqlite3` API signatures).

## 10. Known limitations
* Same as the Node.js version (stand-in tables/auth, no head-to-head tiebreakers, group chips from real group names).
* Tie display order uses a case-insensitive name comparison instead of ICU `localeCompare`.
* "Updated …" time in the UI is hand-formatted in English.

## 11. Remaining work (other steps)
Cricket table (1.11), knockout auto-advance (1.12), notifications (1.13).
