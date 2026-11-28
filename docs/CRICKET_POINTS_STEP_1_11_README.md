# Step 1.11 — Cricket Points Table (Flutter / Dart)

Bangladesh Sports Platform. Original Node.js version-ta puro Dart e convert kora hoyeche (engine, rules, validation, UI, tests).

## GitHub diye APK build
1. Ei folder-er sob file GitHub repo te upload koro (`main` branch).
2. **Actions** tab → *Build APK* automatic chole (ba *Run workflow* chapo).
3. Shesh hole run page-er **Artifacts → cricket-points-table-apk** theke APK download koro.

`android/` folder na thakle workflow nijei `flutter create` diye banay, INTERNET permission add kore.
`flutter analyze` ar `flutter test` fail korleo APK build hobe (oi duto step `continue-on-error`); log dekhe vul pele janio.

Computer e: `flutter pub get && flutter test && flutter run`

Demo data bondho korte: `flutter build apk --release --dart-define=DEMO=false`

## Node → Dart mapping
| Node.js | Dart |
|---|---|
| `src/engine/overs.js` | `lib/engine/overs.dart` |
| `src/engine/points.js` | `lib/engine/points.dart` |
| `src/engine/nrr.js` (NRR + `evaluateMatch`) | `lib/engine/nrr.dart` |
| `src/engine/standings.js` | `lib/engine/standings.dart` |
| `src/service.js` | `lib/service.dart` |
| `src/db.js` + `src/schema.sql` (SQLite) | `lib/data/database.dart` + `models.dart` (in-memory, `tx()` = commit/rollback) |
| `src/admin/setup.js` | `lib/data/setup.dart` |
| `src/errors.js` | `lib/core/app_error.dart` |
| `scripts/seed-demo.js` | `lib/seed_demo.dart` |
| `public/index.html` | `lib/ui/*` |
| `test/*.test.js` | `test/*_test.dart` |
| `src/server.js` (HTTP) | not needed in the app: endpoints are functions in `service.dart` |

## API → functions
`listTournaments`, `getStandings(tid, groupId?)`, `getTeamDetail(tid, teamId)`, `submitResult(actor, tid, matchId, body)`,
`revertResult`, `recalculate` / `recalculateGroup`, `authenticate(header)` / `authenticateToken(token)`.
Result body ager moto: `{resultType, innings:[{battingTeamId, runs, wickets, overs:"19.4"}x2], dlsApplied?, winnerTeamId?}`.
Points / NRR / winner client theke dile `CLIENT_VALUES_REJECTED` (400).

## Rules (change hoyni)
- MP = W + L + Tied + Abandoned/No Result. Default points 2/0/1/1, tournament config thakle seta jitbe.
- NRR: exact ball; all out ⇒ full quota; successful chase ⇒ actual balls; abandoned/NR bad; DLS match count hoy kintu NRR theke bad ar flagged.
- Ranking: PTS → NRR → tie-break `wins`; full tie hole same POS.
- Standings table derived; submit / correct / revert e group-wise transaction e rebuild hoy.

## Notes
- Data ekhon memory te thake (app bondho korle demo data abar toiri hoy). Real database (sqflite/Supabase) pore jora jabe, `Db` class replace korlei hobe.
- `getTeamDetail` e match-er `oversAllotted` ekhon use hoy (Node version e shudhu tournament overs use hoto) — ODI/custom-over match e history result `?` hoye jawar bug thik kora.
