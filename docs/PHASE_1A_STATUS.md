# Phase 1A status (Steps 1.1 to 1.16)

Read this first. Everything from Step 1.4 onward was written without a Flutter SDK, so
**nothing from Step 1.4 onward has been compiled, analyzed or run**, and none of the SQL has
been run on PostgreSQL. The first GitHub Actions run will show errors; fix them step by step.

## Where each step lives

| Step | What | Where | Connected to the app |
|---|---|---|---|
| 1.1 to 1.5 | login, location, tournament create, status, Home | `lib/` | yes |
| 1.6 Search and filter | `/search`, Home search bar | `lib/features/search` | yes (SQL view over the real tournaments) |
| 1.7 Team registration | 8 screens, offline sync, start check | `lib/features/team`, `registration`, `lib/core/team` | yes |
| 1.8 Fixture generator | 5 formats | `lib/features/fixture` | yes (demo data when no Supabase) |
| 1.9 Match management | 5 screens | `lib/features/matches` | yes, but the cache and outbox are in memory |
| 1.10 Football points table | on-device table from saved matches (own port, `lib/features/standings`) and the Dart server + web page from your port (`services/football_points_table_server`) | both | the on-device table is connected, the server is a separate service |
| 1.11 Cricket points table (NRR) | `packages/cricket_points_table` | `/dev/cricket-points` (developer tools) | **demo data only** |
| 1.12 Knockout auto-advance | `packages/bsp_knockout_core`, `bsp_knockout_server`, `bsp_knockout_ui` | bracket screens `/tournaments/:id/bracket` and `/manage` | needs the server (`KNOCKOUT_API_BASE`) |
| 1.13 Notifications | `packages/bsp_notifications_app`, `services/notifications_server` | `/notifications` | needs the server (`NOTIFICATIONS_API_BASE`) |
| 1.14 Admin panel | `lib/features/admin` | `/admin` | demo data only |
| 1.15 Basic safety | `lib/features/safety` | report and review on the tournament page (with Supabase), `/my-sports/reports`, `/admin/reports`, `/admin/reviews` | yes with Supabase (`0009`) |
| 1.16 Alpha test | `qa/step_1_16` | test plan, report, scripts | to run on a real phone |

## What works end to end today

Tournament, status, registration of teams, fixture, matches and results, and the **football
points table** (calculated on the phone from the saved matches: 3 points for a win, 1 for a
draw; ranked by points, goal difference, goals for; ties share a position).

## What is not connected yet (read before testing)

1. **Cricket points table (1.11)** runs on its own demo data. The match result of Step 1.9
   does not say which team batted first, and net run rate needs it. Connect it when the
   scoring step saves the batting order.
2. **Knockout (1.12)** is a separate server with its own PostgreSQL migration
   (`packages/bsp_knockout_server/db/migrations`). It expects integer ids and the columns
   `matches.team_a_id` and `team_b_id`; this project uses text tournament ids, uuid match ids
   and `home_team_id` / `away_team_id`. Adapt the migration and the server repository before
   using it. The app shows "not connected" until `KNOCKOUT_API_BASE` is set in the build.
3. **Notifications (1.13)** server has its own SQLite database and its own sign-in tokens.
   The app sends the Supabase access token, so the server must learn to verify it. Push
   (FCM) is not built. "Not connected" is shown until `NOTIFICATIONS_API_BASE` is set.
4. **Football server (1.10)** also keeps its own SQLite data. The app does not call it.
5. **Safety (1.15)** needs Supabase. Reports now accept text tournament ids (`0009` changed
   `target_id` to text). Run `0005` to `0009` on a scratch Supabase project first.
6. **Admin (1.14)** shows demo data. Real admin rights must come from the server.
7. Steps 1.8, 1.9, 1.11 to 1.14 bring their own colours and strings, not the app design
   system yet. Step 1.9 data is lost when the app is closed until it uses the project database.
8. Still open: the full database schema of Step 0.2. Present: profiles, tournaments, status
   history, teams, registrations, fixtures, matches, match results, safety. Missing: a
   notifications table and a locations table (locations are typed text and district codes in
   the app), the design system check on a phone (0.5), search
   by location id (locations have no ids), poster pictures (no picture address yet).
9. The Fan (দর্শক) role is now offered in the profile form with Organizer and Player (roadmap
   Step 1.1). It is a preference only; it gives no permission.

## Build and test

* App: `flutter pub get`, `flutter analyze`, `flutter test` (nested packages are excluded
  from the root analysis).
* Packages and servers have their own workflows: `.github/workflows/knockout-ci.yml` and
  `.github/workflows/packages-ci.yml`.
* Build options for the optional servers: `--dart-define=KNOCKOUT_API_BASE=...`,
  `--dart-define=NOTIFICATIONS_API_BASE=...`.

## SQL (run in this order after 0001 to 0004)

`0005_team_registration`, `0006_search`, `0007_fixture_generator`, `0008_match_management`,
`0009_basic_safety`. Tournament ids are text everywhere. Not run yet.
