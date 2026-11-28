# STEP 1.14 — Basic Admin Panel (Flutter module)

Delivery report (honest):

## Built
Dashboard (10 stats, pending list, recent users/organizers/reports, quick actions), Tournament Approval
(list, search, status filter, full details A–E, approve, reject with reason + quick reasons), User
Management (list, search, filters incl. role/location/recent, details, block/unblock), Organizer
Management (same + tournament count and status summary), Reports (read-only list/search/filter/details),
Admin Action History (search + action filter), access gate (login / 403 page), responsive layout
(sidebar on desktop, drawer + cards on phone), loading / empty / error / network-error states,
confirmation modals, Bangla + English, masked phone numbers (permission flag), pending badge in menu.

## Rules enforced in the data layer (`in_memory_admin_repository.dart`)
401/403 on every call (re-verified against stored user, not just the session); approve only from
pendingApproval; duplicate approval, cancelled/draft approval, stale-version (concurrent admin) all
rejected; reason required on reject; no self-block; last-admin guard; block never deletes data;
every action written to an append-only log.

## NOT done / limitations (please read)
1. **Not compiled and not run.** The build environment had no Flutter/Dart SDK. I wrote it carefully,
   but expect a few small compile/analyze fixes on the first `flutter analyze` / `flutter test`.
   The tests are written but have NOT been executed.
2. **No real backend.** Data comes from `InMemoryAdminRepository` + `DemoSeed` (demo data, banner shown).
   Real DB/API/403 enforcement needs your backend (Krom 3). `backend_reference/admin_1_14.sql` is an
   untested reference. Until then, "Admin Security" is enforced only inside the app's data layer, which is
   not real security.
3. I did not see your project, so I could not integrate with your real role/status enums, theme, routes or
   notification module. Nothing existing was modified (new files only).
4. Organizer "blocked" is modelled as a separate privilege status from the user account status.
5. Phone numbers are masked unless `AdminSession.canViewFullContact` is true.

## Files
lib/features/admin/{models,data,state,l10n,ui}/*, test/features/admin/*, backend_reference/admin_1_14.sql,
docs/INTEGRATION.md
