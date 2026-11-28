# BD Sports - Step 1.7 Team Registration

Copy `lib/`, `supabase/` and `test/` into the project root, then apply the
files in `patches/` by hand (routes, main.dart, start check, profile tiles,
three string files). Extra strings are listed in `patches/EXTRA_STRINGS.txt`.

## NOT verified
Written without access to the project and without a Flutter SDK:
`flutter analyze`, `flutter test`, the SQL and a build were NOT run.
Fix import paths and constructors if they differ.

## Assumptions (check these first)
- Import paths: `core/security/input_validators.dart`, `core/security/rate_limiter.dart`,
  `core/config/env.dart`, `core/network/connectivity_providers.dart`,
  `core/l10n/app_language.dart` (enum AppLanguage { bn, en }),
  `core/widgets/{user_avatar,team_crest,brand_app_bar,neon_tab_bar,neon_dropdown_field,
  location_picker_field,empty_state_card,app_badge,glass_card,neon_*}.dart`,
  `core/auth/{photo_picker,user_store,access_policy,app_user,current_user_provider}.dart`.
- `internetReachableProvider` may be a bool or an AsyncValue<bool>: the one adapter
  is `asOnline` in `registration_providers.dart`.
- `AppUser` tests use the constructor (id, displayName, accountRole, tournamentRoles,
  isSuspended); add `phone`, `area`, `sportsRole` if they are required.
- `AppRoutes` helper functions (`teamDetailPath` ...) come from the patch.
- The outbox sends operations in the order they were queued.
- `RateLimiter(maxActions:, window:)` and `SyncRejected.reason` exist as described.

## Screens implemented (mark as built in the screen list)
create.team, mine.teams, mine.registrations, tournament.register, manage.teams,
team.detail, team.squad, team.edit.

## Added on top of the spec
- `team.delete` operation (deleting a saved team) and `from` in withdraw/decide payloads
  (so a refused change can restore the old status); `description` in registration.players.
- Extra files: registration_store.dart, team_image_store.dart, local_registration_base.dart,
  local_team_ops.dart, local_public_ops.dart, players_edit_sheet.dart, team_image.dart,
  rule_issue_text.dart, features/tournament_format.dart.

## Known gaps
- Pictures of other people's teams show initials until the server file exists and the
  Supabase public URL is reachable (no image cache package).
- Widget and route tests are thinner than section 16 asks for (wizard step
  flows, applications tabs, public page privacy in all looks are not covered yet).
- No automatic promotion from the waiting list (by design).
