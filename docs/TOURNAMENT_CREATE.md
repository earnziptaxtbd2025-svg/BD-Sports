# Create Tournament (Step 1.3)

An organizer makes a tournament in five steps, in about 5 to 10 minutes. The design
follows the "Create Tournament" reference screens (stepper with Basic Info, Rules,
Prize and Fee, Location, Preview).

## Screens built in this step

| Screen | Address | Who |
|---|---|---|
| Create a tournament | `/create/tournament` | Signed in, may create a tournament |
| My tournaments | `/my-sports/tournaments` | Signed in |
| Tournament page | `/t/:id` | Anyone for a published tournament; only the organizer for a draft or one waiting for review |

## The five steps

1. **Basic info**: name, sport (football or cricket), start and end date, number of
   teams, description (optional), poster (optional).
2. **Rules**: how the tournament is played (knockout, league, group stage, group and
   knockout, double elimination). Cricket: T10, T20 or ODI and the overs. Football:
   minutes of one match. Age limit (optional), rules text, registration deadline
   (optional), and **what a team gives when it registers**.
3. **Prize and fee**: entry fee (0 is free), prize money for first, second and third place,
   awards for single players, other prizes, prize photo.
4. **Location**: area (division, district, upazila, union, village or city address), ground
   name with map pin or Google Maps link, ground photo, organizer name, club or
   organization, contact phone.
5. **Review**: everything on one page. Two buttons: **Submit for review** (status
   "Waiting for review") and **Save as draft**.

## What a team gives when it registers

The organizer chooses one of two ways in step 2:

| Choice | The team gives | Good for |
|---|---|---|
| **Captain only** | Team name, captain name and phone | Small village tournaments, quick |
| **Captain and players** (default) | The same, and the name of every player, between a smallest and a largest squad (football starts at 7 to 15, cricket at 11 to 15) | Age checks and squad lock (Steps 1B.7 and 1B.8) |

The choice is saved as `entryMode` (`captainOnly` or `fullSquad`) with `minPlayers` and
`maxPlayers`. Team Registration (Step 1.7) reads it and asks only for what the organizer
chose.

## Rules the form follows

* Dates are whole days. Start cannot be in the past, end cannot be before start, the
  registration deadline (if given) is today or later and not after the start.
* Money is whole taka. Empty prize means no prize. An entry fee of 0 means free.
* Minimum squad is never above the maximum (the two counters keep each other right).
* Awards offered depend on the sport (football: top goalscorer, best goalkeeper;
  cricket: best batsman, best bowler).
* Online payment is not in this step. The form says that teams pay the organizer
  directly. Online payment is Step 5.5.
* Leaving the form with something typed asks first. Back goes to the previous step.

## Where the data goes

* Saved **on the phone first** (`LocalTournamentRepository`, shared preferences), so
  creating a tournament works without internet. The screens only know the
  `TournamentRepository` contract, so the server can replace it later.
* When Supabase is configured, the tournament is also queued in the outbox
  (`tournament.save`) and sent when online. It is an upsert on the tournament id, safe to
  send twice.
* Pictures stay on the phone for now (each at most 400 KB, already shrunk to 1024 or 800
  pixels). Uploading them to storage is part of the backend stage.
* Status after creating: `pendingApproval` (Submit) or `draft` (Save as draft). Moving to
  `published` is Step 1.4 and the admin panel (Step 1.14).

## Server table

Run `supabase/migrations/0003_tournaments.sql` once (after 0001 and 0002).

* Anyone can read a published tournament (public link). The organizer reads their own.
* A person creates only their own tournament, only as `draft` or `pending_approval`,
  and not while suspended.
* The organizer can change a tournament only while it is a draft or waiting for review,
  and can never publish it.
* Checks repeat what the app checks (lengths, dates, amounts, phone format).

## Not in this step (on purpose)

* Quick Create Wizard with templates: Step 1B.14.
* Editing a tournament after creating it, status changes: Step 1.4.
* Teams, fixtures, points table on the tournament page: Steps 1.7 to 1.12.
* Share link, QR code and public page for browsers: Step 1B.10.
* Saving a half-filled form when the app is closed.

## Files

```
lib/core/tournament/          model, enums, validators, draft, repository, sync handler
lib/core/widgets/             neon_choice_chips, neon_counter, neon_date_field, photo_slot
lib/features/create/          create_tournament_page.dart (wizard), create_tournament_steps.dart
lib/features/tournament/      tournament_summary.dart, tournament_detail_page.dart
lib/features/my_sports/       my_tournaments_page.dart
supabase/migrations/0003_tournaments.sql
test/tournament_model_test.dart, test/create_tournament_test.dart
```
