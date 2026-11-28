# STEP 1.8 — FIXTURE GENERATOR

BD Sports · Phase 1A · Step 1.8. Engine, data model, rules, SQL migration,
offline-first repository, Riverpod state, screens A–F, routes, strings, demo
mode and 10 test files.

## Honest status

| Check | Result |
|---|---|
| Python mirror of the algorithms (`tools/verify_fixture_logic.py`) | **127 checks passed** (ran) |
| SQL migration on a real PostgreSQL 16 (`tools/run_sql_tests.py`) | **57 passed, 0 failed** (ran) |
| `dart format`, `flutter analyze`, `flutter test` (10 Dart test files), Android build | **NOT RUN** — no Dart/Flutter SDK was available. All Dart code (domain, engine, data, application, UI, tests) has never been compiled. Only a brace/import-path sanity script was run. Expect small compile/test fixes on first run. |

## Layout

```
lib/features/fixture/
  domain/        models, enums, defensive JSON
  engine/        FixtureRules + 5 generators, validator, preview builder, TeamArranger
  data/          ports (KeyValueStore, FixtureRemote, FixtureAccess), outbox, local repo,
                 sync handler, OfflineFirstFixtureRepository, SupabaseFixtureRepository,
                 demo data/remote, SharedPrefsKeyValueStore
  application/   FixtureWizardController (Riverpod), state, providers
  presentation/  fixture_ui_kit.dart, l10n/, widgets/, screens/
  routes/        fixture_route_paths.dart, fixture_routes.dart
supabase/migrations/20261123000000_step_1_8_fixture_generator.sql
test/            fixture_rules, 5 generators, models, repository, widgets(+strings), routes
```

## Integrate (5 steps)

1. Copy `lib/features/fixture`, `test/`, `supabase/`; replace the package name
   (`sed -i 's#package:bd_sports_fixture/#package:YOUR_APP/#' test/*.dart test/support/*.dart`).
   Add to your pubspec: flutter_riverpod, go_router, shared_preferences, supabase_flutter.
2. Router: `GoRouter(routes: [..., ...fixtureRoutes()])`.
3. ProviderScope overrides (production):
   `fixtureKeyValueStoreProvider -> SharedPrefsKeyValueStore(prefs)`,
   `fixtureRemoteProvider -> SupabaseFixtureRepository(client)`,
   `fixtureAccessProvider -> SupabaseFixtureAccess(client)` (or your AccessPolicy).
   Or simply use `fixtureOverrides(...)`. Demo mode (`demoMode: Env.devToolsEnabled`) —
   in demo mode everything is in memory, nothing is written to Supabase.
4. Design system: only `presentation/fixture_ui_kit.dart` builds visuals. Re-implement
   FxScaffold/FxCard/FxButton/FxBadge with StadiumBackground+BrandAppBar / GlassCard /
   NeonButton / AppBadge and `context.palette` / `context.appText`.
5. Strings: either keep `FixtureStrings`, or copy `fixtureStringsEn/Bn` into
   `strings_en.dart`/`strings_bn.dart` and make `FixtureStrings.t` delegate to AppStrings;
   `FixtureStrings.debugAllTexts()` feeds `debugAllTexts`.
6. Migration: rename to your next number and ADAPT section 2 (helper functions).
   Assumed tables: `tournaments(id, organizer_id, is_published)`,
   `team_registrations(tournament_id, team_id, status)`, `teams(id, name, logo_path)`,
   `profiles(id, is_suspended)`. SupabaseFixtureRepository assumes the same column
   names plus the RPCs `load_fixture`, `confirm_fixture`, `replace_fixture`.

## Host hand-over (no guessing of your classes)

`integration/fixture_integration.dart`: `fixtureOverrides(store, remote, access, demoMode)`
(pass `Env.devToolsEnabled` as `demoMode`), `FixtureAccessAdapter` (wrap your AccessPolicy,
fails closed), `fixtureScreenRegistry` (ids, paths, title keys) and `fixtureDebugAllTexts()`.
Drafts live in `data/fixture_draft_store.dart` (`FixtureDraftStore`).

## Screens / IDs

| Screen | ID | Path |
|---|---|---|
| Tournament picker | `tournament.fixture.select` | `/fixture` |
| A Dashboard | `tournament.fixture` | `/tournaments/:id/fixture` |
| B Teams + format | `tournament.fixture.generate` | `.../generate` |
| C Configuration | `tournament.fixture.configure` | `.../configure` |
| D Arrangement | `tournament.fixture.arrange` | `.../arrange` |
| E Preview | `tournament.fixture.preview` | `.../preview` |
| F Saved fixture + versions | `tournament.fixture.view` | `.../view?version=n` |

Preview actions: Shuffle, Edit Arrangement, Regenerate Preview, Reset Arrangement,
Save Draft, Confirm Fixture. Confirm needs a dialog; replacing an existing fixture needs a
second dialog. Unauthorized / not-found / failed states are shown on every screen.

## Behaviour notes

- Confirm is local-first: validated, saved on the device as the next version, queued in the
  outbox (operation id = fixture id, idempotent), then synced; offline shows "Waiting to sync".
- Teams are never modified; only approved teams from the tournament can be selected.
- Double elimination: grand final is one match; reset final is off and has no toggle.
- Knockout / double elimination: 8, 16, 32 teams. League min 3 teams. Group formats 4–64.
- Out of scope: results, live score, standings, auto-advancement, notifications.

## Known limitations / assumptions

- Group + Knockout needs groups × qualifiers to be 8, 16 or 32 slots' power of two; no best-third logic.
- Team logos are initials only (logo loading belongs to the host app).
- Bangla is the default language; English if the locale is `en`.
- Supabase column names in `SupabaseFixtureRepository` are assumptions (see step 6).
- Widget tests use the demo repository through provider overrides, not a live Supabase.

## Every added string (English; Bangla in `fixture_strings_bn.dart`)

| Key | English |
|---|---|
| `fixture.title` | Fixture Generator |
| `fixture.tournaments.title` | Choose a tournament |
| `fixture.tournaments.subtitle` | Pick the tournament you want to create a fixture for. |
| `fixture.tournaments.empty` | You do not manage any tournament yet. |
| `fixture.tournaments.teams` | {n} approved teams |
| `fixture.retry` | Try again |
| `fixture.back` | Back |
| `fixture.next` | Next |
| `fixture.cancel` | Cancel |
| `fixture.close` | Close |
| `fixture.loading` | Loading… |
| `fixture.demo.banner` | Demo mode: sample data only. Nothing is saved to the real server. |
| `fixture.dashboard.title` | Fixture |
| `fixture.dashboard.noFixture` | No fixture yet |
| `fixture.dashboard.noFixtureBody` | Generate a fixture from the approved teams of this tournament. |
| `fixture.dashboard.hasFixture` | Active fixture |
| `fixture.dashboard.generate` | Generate Fixture |
| `fixture.dashboard.regenerate` | Generate a new version |
| `fixture.dashboard.view` | View Fixture |
| `fixture.dashboard.teams` | Approved teams |
| `fixture.dashboard.version` | Version {n} |
| `fixture.dashboard.resumeDraft` | You have an unfinished draft. |
| `fixture.select.title` | Teams and format |
| `fixture.select.teamsHeader` | Select teams |
| `fixture.select.selected` | {n} selected |
| `fixture.select.selectAll` | Select all |
| `fixture.select.clear` | Clear |
| `fixture.select.noApproved` | No approved teams found for this tournament. |
| `fixture.select.formatHeader` | Choose a format |
| `fixture.select.continue` | Continue |
| `fixture.select.needFormat` | Choose a format to continue. |
| `fixture.select.teamsRequired` | This format needs at least {n} teams. |
| `fixture.select.sameTeamNote` | Only approved teams can be selected. |
| `fixture.format.knockout` | Knockout |
| `fixture.format.league` | League |
| `fixture.format.groupStage` | Group Stage |
| `fixture.format.groupKnockout` | Group + Knockout |
| `fixture.format.doubleElimination` | Double Elimination |
| `fixture.format.knockout.desc` | Lose once and you are out. 8, 16 or 32 teams. |
| `fixture.format.league.desc` | Everyone plays everyone. Single or double round robin. |
| `fixture.format.groupStage.desc` | Teams are split into groups and play inside them. |
| `fixture.format.groupKnockout.desc` | Group stage first, then a knockout of the qualifiers. |
| `fixture.format.doubleElimination.desc` | A second chance through the losers bracket. 8, 16 or 32 teams. |
| `fixture.config.title` | Configuration |
| `fixture.config.roundRobin` | Round robin |
| `fixture.config.single` | Single (each pair once) |
| `fixture.config.double` | Double (home and away) |
| `fixture.config.groups` | Number of groups |
| `fixture.config.qualifiers` | Qualifiers per group |
| `fixture.config.arrangement` | Team arrangement |
| `fixture.config.method.automatic` | Automatic |
| `fixture.config.method.random` | Random |
| `fixture.config.method.manual` | Manual |
| `fixture.config.method.automatic.desc` | Teams are placed by seed. |
| `fixture.config.method.random.desc` | Teams are drawn randomly. You can redo it. |
| `fixture.config.method.manual.desc` | You place every team yourself. |
| `fixture.config.deInfo` | The grand final is a single match. A reset final is not enabled. |
| `fixture.config.groupSizes` | Group sizes: {sizes} |
| `fixture.config.summary` | {teams} teams · {matches} matches expected |
| `fixture.config.preview` | Preview fixture |
| `fixture.config.byeNote` | With an odd number of teams one team rests each round (bye). |
| `fixture.arrange.title` | Arrange teams |
| `fixture.arrange.hint` | Drag, or use the arrows, to change the order. Slots decide the matches. |
| `fixture.arrange.undo` | Undo |
| `fixture.arrange.reset` | Reset arrangement |
| `fixture.arrange.shuffle` | Shuffle |
| `fixture.arrange.moveUp` | Move {team} up |
| `fixture.arrange.moveDown` | Move {team} down |
| `fixture.arrange.swap` | Swap with… |
| `fixture.arrange.swapWith` | Swap {team} with |
| `fixture.arrange.moveToGroup` | Move to group |
| `fixture.arrange.group` | Group {name} |
| `fixture.arrange.slot` | Slot {n} |
| `fixture.arrange.seed` | Seed {n} |
| `fixture.arrange.matchPreview` | Preview |
| `fixture.arrange.removeTeam` | Remove {team} |
| `fixture.preview.title` | Fixture preview |
| `fixture.preview.notSaved` | Not saved yet. This is only a preview. |
| `fixture.preview.teams` | Teams |
| `fixture.preview.matches` | Matches |
| `fixture.preview.rounds` | Rounds |
| `fixture.preview.groups` | Groups |
| `fixture.preview.shuffle` | Shuffle |
| `fixture.preview.editArrangement` | Edit Arrangement |
| `fixture.preview.regenerate` | Regenerate Preview |
| `fixture.preview.resetArrangement` | Reset Arrangement |
| `fixture.preview.saveDraft` | Save Draft |
| `fixture.preview.confirm` | Confirm Fixture |
| `fixture.preview.draftSaved` | Draft saved on this device. |
| `fixture.preview.confirmed` | Fixture confirmed. |
| `fixture.preview.noPlan` | The preview could not be generated. |
| `fixture.preview.bracketTab` | Bracket |
| `fixture.preview.roundsTab` | Rounds |
| `fixture.preview.groupsTab` | Groups |
| `fixture.confirm.title` | Confirm this fixture? |
| `fixture.confirm.body` | The fixture for {n} teams ({m} matches) will be saved. Match results are not part of this step. |
| `fixture.confirm.yes` | Yes, confirm |
| `fixture.replace.title` | Replace the existing fixture? |
| `fixture.replace.body` | This tournament already has a confirmed fixture (version {v}). Confirming creates a new version and the old one is kept as history. |
| `fixture.replace.yes` | Yes, replace it |
| `fixture.leave.title` | Leave without saving? |
| `fixture.leave.body` | Your preview will be kept until you leave this tournament. |
| `fixture.view.title` | Saved fixture |
| `fixture.view.empty` | There is no confirmed fixture for this tournament. |
| `fixture.view.versions` | Versions |
| `fixture.view.versionItem` | Version {n} · {status} |
| `fixture.view.current` | Current |
| `fixture.view.history` | History |
| `fixture.view.createdAt` | Created {date} |
| `fixture.round.final` | Final |
| `fixture.round.semiFinal` | Semi-final |
| `fixture.round.quarterFinal` | Quarter-final |
| `fixture.round.roundOf` | Round of {n} |
| `fixture.round.matchday` | Matchday {n} |
| `fixture.round.winnersPrefix` | Winners · {name} |
| `fixture.round.losersRound` | Losers round {n} |
| `fixture.round.losersFinal` | Losers final |
| `fixture.round.grandFinal` | Grand final |
| `fixture.round.resetFinal` | Reset final |
| `fixture.round.bye` | Rest: {teams} |
| `fixture.match.number` | Match {n} |
| `fixture.match.vs` | vs |
| `fixture.match.tbd` | To be decided |
| `fixture.slot.winnerOf` | Winner of match {n} |
| `fixture.slot.loserOf` | Loser of match {n} |
| `fixture.slot.groupPosition` | Group {group} #{pos} |
| `fixture.stage.league` | League |
| `fixture.stage.group` | Group stage |
| `fixture.stage.knockout` | Knockout |
| `fixture.stage.winners` | Winners bracket |
| `fixture.stage.losers` | Losers bracket |
| `fixture.stage.grandFinal` | Grand final |
| `fixture.status.draft` | Draft |
| `fixture.status.confirmed` | Confirmed |
| `fixture.status.superseded` | Replaced |
| `fixture.sync.synced` | Synced |
| `fixture.sync.pending` | Waiting to sync |
| `fixture.sync.syncing` | Syncing… |
| `fixture.sync.failed` | Sync failed |
| `fixture.sync.retry` | Retry sync |
| `fixture.sync.offlineNote` | Saved on this device. It will sync when you are online. |
| `fixture.error.unauthorized.title` | No permission |
| `fixture.error.unauthorized.body` | Only the organizer of this tournament can manage its fixture. |
| `fixture.error.notFound.title` | Tournament not found |
| `fixture.error.notFound.body` | This tournament does not exist or is no longer available. |
| `fixture.error.failed.title` | Could not load |
| `fixture.error.failed.body` | Something went wrong. Check your connection and try again. |
| `fixture.issue.tournamentNotFound` | Tournament not found. |
| `fixture.issue.unauthorized` | You are not allowed to manage this fixture. |
| `fixture.issue.teamNotApproved` | Only approved teams can be used. |
| `fixture.issue.duplicateTeam` | A team was selected more than once. |
| `fixture.issue.unknownTeam` | A selected team does not belong to this tournament. |
| `fixture.issue.missingTeam` | A team is missing from the arrangement. |
| `fixture.issue.invalidTeamCount` | {count} teams is not allowed for this format (allowed {min}-{max}; brackets need 8, 16 or 32). |
| `fixture.issue.notEnoughApprovedTeams` | Not enough teams: you have {have}, at least {need} are needed. |
| `fixture.issue.invalidGroupConfig` | The group settings are not valid for the selected teams. |
| `fixture.issue.emptyGroup` | Every group needs at least one team. |
| `fixture.issue.teamInMultipleGroups` | A team is in more than one group. |
| `fixture.issue.invalidQualification` | The number of qualifiers does not fit the groups. |
| `fixture.issue.invalidKnockoutSlots` | The qualifiers cannot fill a knockout bracket of 8, 16 or 32 slots. |
| `fixture.issue.existingFixtureNeedsConfirmation` | A fixture already exists. Confirm replacing it first. |
| `fixture.issue.notConfirmed` | The organizer has to confirm before saving. |
| `fixture.issue.invalidFixture` | The fixture is not valid and was not saved. |
| `fixture.issue.matchCountMismatch` | The number of matches is wrong. |
| `fixture.issue.duplicatePairing` | The same pairing appears twice in a round robin. |
| `fixture.issue.roundTeamConflict` | A team plays twice in the same round. |
| `fixture.issue.invalidBracketLink` | A bracket link is broken. |
| `fixture.issue.generic` | Something is wrong with the fixture. |
| `fixture.a11y.teamSelected` | {team}, selected |
| `fixture.a11y.teamNotSelected` | {team}, not selected |
| `fixture.a11y.formatSelected` | {format}, selected |
| `fixture.a11y.match` | Match {n}: {a} versus {b} |

## FixtureIssueCode (all have messages)

tournamentNotFound, unauthorized, teamNotApproved, duplicateTeam, unknownTeam,
missingTeam, invalidTeamCount, notEnoughApprovedTeams, invalidGroupConfig,
emptyGroup, teamInMultipleGroups, invalidQualification, invalidKnockoutSlots,
existingFixtureNeedsConfirmation, notConfirmed, invalidFixture,
matchCountMismatch, duplicatePairing, roundTeamConflict, invalidBracketLink.
