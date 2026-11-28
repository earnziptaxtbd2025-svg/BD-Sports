# Step 1.9 — Match Management (BD Sports)

Written WITHOUT access to the existing repository. Nothing here has been compiled
or run (no Flutter/Dart/Supabase in the authoring environment). Treat the first
`flutter analyze` as the real verification and send me the errors to fix.

## Copy into the project
- `supabase/migrations/20261123000000_step_1_9_match_management.sql` -> use the next real migration number
- `lib/features/matches/**` and `test/features/matches/**`
- Package name in tests is `bd_sports` -> change to your pubspec `name:`

## Dependencies (only if missing): intl, url_launcher (flutter_localizations already ships intl)

## 4 integration points (the only places that touch your existing code)
1. **Schema names** in the SQL header: tournaments(organizer_id,status,start_date,end_date,sport),
   teams, team_registrations(status='approved'), matches (Step 1.8). Rename in SQL + `_matchSelect`
   (supabase_match_remote.dart) if different. Replace `match_can_manage()` with your AccessPolicy.
2. **Local DB**: implement `MatchLocalCache` over your existing local database; override `matchCacheProvider`.
3. **Outbox**: implement `MatchOutbox` over your existing outbox/SyncHandler; call
   `ref.read(matchRepositoryProvider).flush()` from your connectivity-restored hook / background sync.
4. **Connectivity**: override `matchConnectivityProvider` with your connectivity service.
   (In-memory defaults are only for tests; they do NOT persist offline.)
Then add `...matchRoutes()` to your GoRouter and merge `matchStrings` into your localization system.

## Not implemented (by spec): live scoring, points tables, knockout advance, rescheduling, walkover.
