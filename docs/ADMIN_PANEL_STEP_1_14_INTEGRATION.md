# STEP 1.14 — Basic Admin Panel: Integration (Flutter)

Copy `lib/features/admin/` into your app and the two test files into `test/features/admin/`
(replace `YOUR_APP` in the test imports with your pubspec `name:`). **No new pubspec packages** are needed
(Flutter SDK only). Needs Flutter 3.10+ (uses `Badge`, `context.mounted`, `DataTable` row heights).

## 1. Show the panel
```dart
import 'features/admin/data/demo_seed.dart';
import 'features/admin/ui/admin_shell.dart';

// Route / screen for the admin panel:
AdminPanelEntry(
  repository: DemoSeed.repository(),          // <- replace with your real repository later
  session: AdminSession(userId: me.id, role: AppRole.admin /* map your role */),
  onLoginRequired: () => /* your existing login navigation */,
  onLogout: () => /* your existing sign-out */,
)
```
Build the `AdminSession` from your existing auth/role system. Only users whose real role is Admin may
ever get an admin session; the repository re-checks this on every call.

## 2. Map your existing enums (do this in one place)
`models/admin_models.dart` has `AppRole` and `TournamentStatus`. Map them to your project's existing
role/status enums (do not add new statuses): approve = pendingApproval -> published, reject -> rejected.

## 3. Language
Bangla is default. To follow your app's own language switch, once at startup:
`S.languageCodeProvider = () => yourLanguageController.code; // 'bn' or 'en'`

## 4. When the backend exists (Krom 3)
Write a class that `implements AdminRepository` (HTTP or Supabase). Keep the same method contracts and
exceptions (`ForbiddenException` for 403, etc). `backend_reference/admin_1_14.sql` has a reference schema
and server-side functions (admin check, row lock, transition check, audit log). Then swap the repository
in step 1. The UI needs no change.

## 5. Blocked organizer / user rules
`InMemoryAdminRepository.canOrganizerCreateTournaments(organizerId)` shows the rule. Call the equivalent
from your existing create-tournament flow AND enforce it again on the backend.
