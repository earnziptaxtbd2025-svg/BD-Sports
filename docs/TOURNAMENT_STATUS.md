# Tournament status (Step 1.4)

A tournament moves through these statuses (roadmap Step 1.4):

Draft, Pending approval, Published, Registration open, Registration closed, Ongoing,
Completed, Cancelled.

## Who can change it

| From | To | Button | Who |
|---|---|---|---|
| Draft | Pending approval | Submit for approval | Organizer |
| Pending approval | Published | Approve and publish | Admin (moderator or super admin) |
| Pending approval | Draft | Withdraw request (organizer) or Send back (admin, reason needed) | Organizer, Admin |
| Published | Registration open | Open registration | Organizer |
| Registration open | Registration closed | Close registration | Organizer |
| Registration closed | Registration open | Reopen registration | Organizer |
| Registration closed | Ongoing | Start tournament | Organizer |
| Ongoing | Completed | Finish tournament | Organizer |
| Any status except Completed and Cancelled | Cancelled | Cancel tournament (reason needed, at least 10 letters) | Organizer, Admin |

Completed and Cancelled are final. A cancelled tournament stays visible to everyone with a
"cancelled" note.

## Where it shows

* The status panel (timeline, buttons, history) is on the tournament page `/t/:id` for the
  organizer and for admins.
* The status badge in My tournaments and on the tournament page follows the latest status.

## Where the data goes

* The new status and a history line are saved **on the phone first** (`TournamentStatusStore`),
  so it works without internet. The saved tournament shows the latest status from the store.
* When Supabase is configured the change is queued (`tournament.status`) and sent to the
  database function `change_tournament_status`. If the server refuses, the phone goes back
  to the old status and writes a "server refused" line in the history.
* The server is the real judge: the status column can only be changed through that function
  (a trigger blocks direct updates).
* Automatic changes (`apply_scheduled_status_changes`, every 5 minutes with pg_cron): Published
  to Registration open at `registration_opens_at`; Registration open to Registration closed
  after the registration deadline (end of that day, Bangladesh time) or when the team limit
  is reached.

## Run in Supabase

Run `supabase/migrations/0004_tournament_status.sql` once, after 0001, 0002 and 0003.

## Later steps plug in here

* Step 1.7 (Team Registration) replaces `registered_team_count` and adds a start check
  through `startChecksProvider`.
* Step 1.8 (Fixtures) adds the "fixtures exist" start check.
* Step 1.14 (Admin panel) lists tournaments waiting for approval for admins.

## Files

```
lib/core/tournament/tournament_status.dart, status_rules.dart, status_change.dart,
  tournament_status_store.dart, tournament_status_service.dart
lib/core/widgets/tournament_status_badge.dart, tournament_status_timeline.dart
lib/features/tournament/presentation/tournament_status_panel.dart, status_actions_card.dart,
  status_history_card.dart
supabase/migrations/0004_tournament_status.sql
test/tournament_status_rules_test.dart, tournament_status_service_test.dart,
  tournament_status_widgets_test.dart
```
