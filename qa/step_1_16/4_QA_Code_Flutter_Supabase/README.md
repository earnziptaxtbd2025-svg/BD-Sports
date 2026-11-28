# bsp_qa - QA code for Bangladesh Sports Platform Phase 1A (Flutter + Supabase)

IMPORTANT: this code was written WITHOUT access to your repository and has NOT been executed
(no Dart/Flutter/Android tools were available when it was written). Run it yourself and treat
failures as findings to investigate - not as proof either way.

## What is in here
| Path | Purpose |
|---|---|
| lib/points_table.dart | Reference (oracle) football table + cricket table with NRR |
| lib/fixtures.dart | Reference league fixtures + knockout bracket (byes, auto-advance, champion rule, correction/duplicate protection) |
| test/*.dart | Unit tests for 1.8, 1.10, 1.11, 1.12 logic (8/16/32 teams, NRR example, duplicates, corrections) |
| sql/01_rls_audit.sql | Schema-independent Supabase RLS/security audit (read-only) |
| sql/02_data_integrity_checks.sql | Integrity checks. TABLE/COLUMN NAMES ARE ASSUMED - rename to your schema first |
| scripts/security_api_test.sh | API authorization tests (anon/regular user cannot write; private tables not readable) |
| scripts/secret_scan.sh | Finds service_role key, private keys, keystore passwords in source/APK |
| scripts/verify_apk.sh | APK integrity, package id, version, permissions, debuggable, signature, SHA-256 |
| scripts/inspect_project.sh | Phase A read-only inventory (deps, Android config, tests, mock data, Supabase tables used) |
| scripts/install_and_smoke.sh | Phase N: adb install, launch, crash/ANR scan |
| scripts/perf_measure.sh | Phase H: cold start x3, memory, jank, crash scan |
| scripts/backup_restore_verify.sh | Phase J: dump + restore into a SEPARATE DB, compare row counts |
| sql/03_alpha_test_data_cleanup.sql | Removes only [ALPHA TEST] records (ROLLBACK by default; assumed schema) |
| docs/*.md | Release Notes, Known Issues, Build Verification, Final Development Report templates |
| scripts/release_build.sh | Analyze, test, secret scan, release build, verify (stops if no signing config) |

## How to use
1. Unit tests: `cd bsp_qa && dart pub get && dart test`
   These verify the REFERENCE rules. To test YOUR app, enter the same match data in the app and
   compare its table/bracket to the oracle output (Football Verify / Cricket Verify sheets do the same).
   Or import your app's real functions in a test and compare them with these.
   Adjust points values / tie-breakers in points_table.dart to your app's actual rules.
2. Security: run `sql/01_rls_audit.sql` in the Supabase SQL editor, then `scripts/security_api_test.sh`
   (use the PUBLIC anon key only; never the service_role key).
3. Integrity: edit then run `sql/02_data_integrity_checks.sql` (read-only).
4. Release (copy `scripts/` into your Flutter project): `./scripts/release_build.sh com.your.app.id`
5. Then install the APK on a phone and complete the APK Verification sheet. A build is not a release proof.
