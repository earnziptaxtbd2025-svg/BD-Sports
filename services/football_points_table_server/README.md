# Bangladesh Sports Platform — Step 1.10: Football Points Table (Dart)

Automatic football standings (league, group stage, group + knockout group tables), recalculated on the
server whenever an authorized organizer enters, edits or reverts a result.

This is a complete Dart port of the original Node.js project: the same API, the same SQL schema, the same
rules and the same test cases. Backend = Dart (`dart:io`), browser UI = Dart compiled to JavaScript.

> **Integration note.** No existing project was available when this step was built, so it ships with the
> minimal supporting tables (`users`, `tournaments`, `tournament_groups`, `teams`,
> `tournament_teams`, `matches`, `match_results` — *Part A* of `db/schema.sql`). When merging into the real
> platform, skip Part A and re-map the SQL in **`lib/src/repository.dart`** (the only file that knows table/column
> names) and the auth helpers in `lib/src/auth.dart`. The engine, services, UI and tests do not change.

## Requirements / setup

* Dart SDK ≥ 3.4 (https://dart.dev/get-dart)
* The system SQLite library (`libsqlite3`) for the `sqlite3` package — Linux: `sudo apt install libsqlite3-dev`;
  macOS ships with it; Windows: put `sqlite3.dll` next to your executable / on `PATH`.

```bash
dart pub get
dart test                        # all tests (engine, service, HTTP)
dart run tool/build_check.dart   # analyze + schema load + compile UI (Dart -> JS) + asset check
dart run tool/dev_seed.dart      # DEV ONLY: fictional demo data in data/dev.sqlite (prints tokens)
DATABASE_PATH=data/dev.sqlite TEAM_DETAIL_URL_TEMPLATE='/teams/{id}' PORT=3000 dart run bin/server.dart
# open http://localhost:3000/?tournament=1
```

The browser UI must be compiled once before the server can serve it (`dart run tool/build_check.dart` does it,
or run `dart compile js web/points_table.dart -o web/points-table.js -O2` directly).

| Env var | Purpose |
|---|---|
| `DATABASE_PATH` | SQLite file (default `data/app.sqlite`) |
| `PORT` | default 3000 |
| `TEAM_DETAIL_URL_TEMPLATE` | the **existing** team-details route, e.g. `/teams/{id}`. Rows link there; if unset, rows are not links (no duplicate team page is created). |

## Project layout

| Path | Purpose |
|---|---|
| `bin/server.dart` | starts the HTTP server (`npm start` equivalent) |
| `lib/src/engine.dart` | pure calculation + ranking + tie handling |
| `lib/src/repository.dart` | all SQL |
| `lib/src/standings_service.dart` | recalculate (transactional), read standings, group filter, admin audit |
| `lib/src/result_service.dart` | submit / edit / revert a result: validation, authorization, transaction |
| `lib/src/auth.dart`, `errors.dart`, `db.dart`, `paths.dart`, `server.dart` | token auth, typed errors, SQLite + transaction helper, project-root lookup, HTTP API + static files |
| `web/index.html`, `web/points-table.css`, `web/points_table.dart` | UI (Dart is compiled to `web/points-table.js`) |
| `db/schema.sql` | Part A stand-in tables + Part B standings tables and invalidation triggers (unchanged) |
| `test/*_test.dart` | engine, service and HTTP tests |
| `tool/build_check.dart`, `tool/dev_seed.dart` | build check; DEV-only demo data |

## How it works

* **`engine.dart`** — pure calculation. PTS = 3W + D, GD = GF − GA, WIN % = W/MP×100 (1 dp, 0 if MP = 0).
  Ranking: PTS → GD → GF; teams equal on all three share a position and are flagged `tied` (no invented tiebreaker).
  A match counts only if: football, `completed`, final result with integer goals 0–99, both teams approved in
  the tournament, not already seen (by id), and — for group formats — a group match where both teams are in that group.
  Skipped matches are reported with a reason (visible in the admin audit).
* **Recalculation is a full rebuild from source results, never an increment.** That is why edits, reverts and
  repeated processing cannot double-count. It runs inside one `BEGIN IMMEDIATE` transaction together with the result write.
* **`tournament_standings`** persists the table (FKs, unique `(tournament, COALESCE(group,0), team)`, CHECK constraints
  enforcing `points = 3W+D`, `GD = GF−GA`, `MP = W+D+L`). **`standings_snapshots`** marks it current; DB triggers delete the
  snapshot whenever teams, groups, matches, results or team names change — so even writes from other modules can never
  leave a stale table. The next read recomputes.
* **Approved teams with no matches appear with zeros.** Pending/rejected/withdrawn teams never appear.

## API

| Method & path | Access | Purpose |
|---|---|---|
| `GET /api/tournaments/:id/standings[?group=<id>]` | public | Standings (ETag + `no-cache`; 304 when unchanged) |
| `PUT /api/matches/:id/result` `{homeGoals, awayGoals}` | organizer (own tournament) / admin | Submit or correct final result; returns fresh standings. Identical resubmission → `unchanged: true` |
| `DELETE /api/matches/:id/result` `{status?: scheduled\|postponed\|cancelled}` | organizer / admin | Revert a result |
| `POST /api/tournaments/:id/standings/recalculate` | organizer (own) / admin | Force trusted recalculation |
| `GET /api/admin/tournaments/:id/standings/audit` | admin | Compare stored vs freshly computed, list skipped matches |
| `GET /api/health` | public | Liveness check |

Auth: `Authorization: Bearer <token>` (SHA-256 hashed at rest). Errors: `{ "error": { "code", "message" } }`
(401 / 403 / 404 / 400 / 422 / 409 / 503 / 500). Any extra field in a result body (e.g. `points`) is **rejected**.

## UI

`web/index.html?tournament=<id>[&group=<groupId>]` — dark-navy / neon-green / electric-blue, rounded glow cards,
horizontally scrollable table with sticky POS + TEAM, group chips only for grouped tournaments, empty / error /
offline states with retry, auto-refresh every 30 s (cheap 304s). Embed it from the existing Tournament Details page
as a "Points Table" tab/link to that URL. No external fonts or images; all dynamic text is inserted with `textContent`.

## Differences from the Node.js version (inherent to the language switch)

* `node:sqlite` → `package:sqlite3`; `node:http` → `dart:io`; `node:test` → `package:test`; the UI uses
  `package:web` + `package:http` and is compiled with `dart compile js`.
* Team-name tie ordering uses a case-insensitive comparison (Dart's core has no ICU `localeCompare`); this affects
  only the *display order* of teams that are already tied, never positions.
* The UI's "Updated …" timestamp is formatted by hand in English (e.g. `Nov 25, 2026, 3:06 PM`) instead of `toLocaleString`.
* Timestamps are stored as ISO-8601 UTC with millisecond precision, exactly like the JS `toISOString()`.

## Known limitations

* Auth, tournament, team, fixture and match tables here are minimal stand-ins (see integration note); fixture
  generation, registration approval UI and the match-entry UI are **not** part of this step.
* Group chips are generated from the tournament's real groups (any names/number), not a fixed A–D list.
* Knockout qualification / bracket advancement (Step 1.12) and cricket tables (1.11) are intentionally not built;
  `engine.dart` is sport-specific and `tournament_standings` is keyed so a cricket engine can sit beside it.
* Head-to-head and other tiebreakers are not implemented by design (spec: show ties).
