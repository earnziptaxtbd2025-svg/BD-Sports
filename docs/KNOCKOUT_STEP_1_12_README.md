# Bangladesh Sports Platform - Step 1.12: Knockout Auto-Advance (Dart / Flutter port)

Complete Dart port of the Node.js `knockout-step-1-12` (backend + web UI + tests + migration).
Nothing was dropped: every feature of the original is here.

| Original (JavaScript)                                  | Dart port                                                                 |
|--------------------------------------------------------|---------------------------------------------------------------------------|
| `src/knockout/bracket.js`, `config.js`, `errors.js`    | `packages/bsp_knockout_core` (pure Dart, shared by server and Flutter)     |
| `dto.js` (public read models)                          | `core/src/dto.dart` (typed DTOs) + `server/src/dto_builder.dart`           |
| `service.js` (engine)                                  | `server/src/service.dart`                                                 |
| `repo.pg.js` / `repo.memory.js`                        | `server/src/repo_pg.dart` / `repo_memory.dart`                            |
| `events.js` (live bus)                                 | `server/src/events.dart`                                                  |
| `handlers.js`, `routes.js`, `index.js`                 | `server/src/handlers.dart`, `routes.dart`, `bin/server.dart` (shelf)       |
| `web/knockout-bracket.js`, `knockout.html`, `organizer.html` | `packages/bsp_knockout_ui` (Flutter widgets + two screens)          |
| `db/migrations/012_*.sql`                              | `db/migrations/` (BIGINT file, UUID variant, down file)                   |
| `test/*.test.js`                                       | `*/test/*.dart` (engine, handlers, SSE, PostgreSQL integration, UI)        |

## Features (all preserved)

- 2-32 teams, byes spread by bit-reversal order, optional third-place match, idempotent `initialize`.
- Winner always read from the stored, confirmed match result (never from the client). Result validation (level scores need a decision, walkover/awarded overrides, bye rules).
- Corrections (CORRECTED / RETRACTED), Final -> champion declared / changed / revoked, loser route to the third-place match.
- Blocked corrections (later match already started) -> nothing changes silently, a **conflict** is recorded; organizer can **retry** or **reset_downstream** (archive + clear), officials cannot resolve.
- Append-only progression history (public-safe, paginated), full rollback on any failure, row locks + deadlock retry, idempotent log (`uq_progression_log_event`).
- Live updates: Server-Sent Events (data-free "changed" signal, PostgreSQL `LISTEN/NOTIFY` across instances), heartbeat, connection cap, polling fallback (10 s / 60 s when live), refresh on app resume.
- Public bracket + organizer console (action queue, conflicts panel, build bracket, history, "Match details" hook), Asia/Dhaka (BST) times, logos with initials fallback.

## Quick start

```bash
# 1. database
psql "$DATABASE_URL" -f db/migrations/012_knockout_progression.sql       # BIGINT ids
# psql "$DATABASE_URL" -f db/migrations/012_knockout_progression.uuid.sql # UUID ids (set ID_SQL_TYPE=uuid below)

# 2. backend
cd packages/bsp_knockout_server && dart pub get
DATABASE_URL=postgres://user:pass@host:5432/db \
SUPABASE_JWT_SECRET=... PORT=8080 ID_SQL_TYPE=bigint CORS_ORIGIN='*' \
dart run bin/server.dart

# 3. tests
cd packages/bsp_knockout_core   && dart test
cd packages/bsp_knockout_server && dart test                 # + DATABASE_URL=... for the PostgreSQL test (disposable DB!)
cd packages/bsp_knockout_ui     && flutter test
```

| Env var               | Meaning                                                                        |
|-----------------------|--------------------------------------------------------------------------------|
| `DATABASE_URL`        | PostgreSQL URL (`?sslmode=require|disable`; SSL is on by default for non-local hosts) |
| `SUPABASE_JWT_SECRET` | verifies `Authorization: Bearer <jwt>` (HS256). Unset = everyone anonymous (read-only API) |
| `ID_SQL_TYPE`         | `bigint` (default) or `uuid` - the type of your id columns                      |
| `PORT`, `CORS_ORIGIN` | listen port, CORS origin for Flutter web                                        |

## Flutter wiring

`pubspec.yaml` of your app:

```yaml
dependencies:
  bsp_knockout_ui:
    path: packages/bsp_knockout_ui
```

```dart
// provider (works with any Riverpod version; the UI package itself has no Riverpod dependency)
final knockoutApiProvider = Provider<KnockoutApi>((ref) => KnockoutApi(
      baseUrl: 'https://your-api.example.com/api',
      getToken: () => Supabase.instance.client.auth.currentSession?.accessToken, // your session accessor
    ));

// go_router
GoRoute(
  path: '/tournaments/:id/knockout',
  builder: (c, s) => Consumer(builder: (context, ref, _) =>
      KnockoutPublicScreen(api: ref.read(knockoutApiProvider), tournamentId: s.pathParameters['id']!)),
),
GoRoute(
  path: '/tournaments/:id/knockout/manage',
  builder: (c, s) => Consumer(builder: (context, ref, _) => KnockoutOrganizerScreen(
        api: ref.read(knockoutApiProvider),
        tournamentId: s.pathParameters['id']!,
        onOpenMatch: (m) => context.push('/tournaments/${s.pathParameters['id']}/matches/${m.id}'),
      )),
),
```

## Step 1.9 hook (Match Management)

After a result is confirmed (and `result_version` bumped), call once - it is safe to call any number of times:

```dart
await knockout.service.reconcileMatch(tournamentId: tid, matchId: mid, actor: actor);
// inside your own transaction: pass tx: repo.txFromSession(session)  (lock the tournament row first)
```

## Adapt-points (the only places that depend on your existing schema)

1. **Column / table names** of Steps 1.3 / 1.7 / 1.8 / 1.9: `server/lib/src/repo_pg.dart` (SQL constants at the top; `registrationsSql` for the Step 1.7 registrations).
2. **Who is an admin / organizer / official**: `Actor(id, role)` is built in `server/lib/src/auth_jwt.dart` (`app_metadata.role`). Replace it with your own authenticator if roles are stored elsewhere.
3. **Hide drafts** from the public API with `canView` in `registerKnockout(...)`.

Numeric ids stay numbers on the wire (same JSON as the Node.js version); UUIDs stay strings.

## Verification status (please read)

This port was written without a Dart/Flutter SDK available in the authoring environment, so it has **not been compiled or run there**.
Source files were checked for balanced syntax, and every JS test scenario was ported. Run `.github/workflows/knockout-ci.yml`
(or the commands above) first: `dart analyze` / `flutter analyze` + the tests will point to any small compile fix immediately.
The PostgreSQL layer uses `package:postgres` v3 and is the part most worth testing against your real database.

---

## Bangla summary (Banglish)

- `packages/bsp_knockout_core` = shared bracket logic (server + Flutter duijon-i use kore).
- `packages/bsp_knockout_server` = backend (Dart, shelf + PostgreSQL). `bin/server.dart` diye run hobe.
- `packages/bsp_knockout_ui` = Flutter UI (public bracket + organizer console, live update).
- GitHub e push korle `.github/workflows/knockout-ci.yml` automatic analyze + test chalabe.
- Prothome CI/`dart test` chalan; kono chhoto compile error thakle seta ekdom specific dekhabe, amake pathale thik kore dibo.
