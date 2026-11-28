#!/usr/bin/env bash
# Phase A: READ-ONLY inventory of a Flutter + Supabase project. Writes qa/Inspection_Inventory.md.
# Usage (from Flutter project root): ./scripts/inspect_project.sh
set -u
OUT=qa/Inspection_Inventory.md; mkdir -p qa
{
echo "# Inspection Inventory (auto-generated, verify manually)"; echo "Generated: $(date -u +%FT%TZ)"
echo; echo "## Version / dependencies"; grep -E '^(name|version):' pubspec.yaml
echo '```'; sed -n '/^dependencies:/,/^dev_dependencies:/p' pubspec.yaml; echo '```'
echo; echo "## State management / routing / backend packages found"
for k in provider riverpod flutter_bloc bloc get_it getx go_router auto_route supabase_flutter firebase_messaging flutter_local_notifications image_picker cached_network_image; do
  grep -q "^\s*$k:" pubspec.yaml && echo "- $k"; done
echo; echo "## Android configuration"
f=$(ls android/app/build.gradle* 2>/dev/null | head -1)
[[ -n "$f" ]] && grep -nE "applicationId|namespace|minSdk|targetSdk|compileSdk|versionCode|versionName|minifyEnabled|isMinifyEnabled|signingConfig|buildTypes|debuggable" "$f"
echo; echo "## Manifest permissions / cleartext"
grep -nE "uses-permission|usesCleartextTraffic|android:label|debuggable" android/app/src/main/AndroidManifest.xml 2>/dev/null
echo; echo "## Existing tests"
echo "- unit/widget tests: $(find test -name '*_test.dart' 2>/dev/null | wc -l)"
echo "- integration tests: $(find integration_test -name '*_test.dart' 2>/dev/null | wc -l)"
echo "- CI workflows: $(ls .github/workflows 2>/dev/null | tr '\n' ' ')"
echo; echo "## Screens / feature folders (lib/)"; find lib -maxdepth 2 -type d | sort | head -80
echo; echo "## Possible MOCK / hardcoded data (review each hit)"
grep -rnEi "mock|dummy|fake|sample_data|lorem|hardcoded|TODO.*(api|backend)|Future\.delayed" lib 2>/dev/null | head -80
echo; echo "## Supabase usage per feature (tables/RPC referenced in code)"
grep -rhoE "\.from\(['\"][a-zA-Z_]+['\"]\)|\.rpc\(['\"][a-zA-Z_]+['\"]" lib 2>/dev/null | sort | uniq -c | sort -rn
echo; echo "## Hardcoded URLs / keys (review; anon key allowed, service_role never)"
grep -rnE "https?://[a-zA-Z0-9./_-]+|supabase\.co|eyJ[A-Za-z0-9_-]{15,}" lib 2>/dev/null | head -40
echo; echo "## Migrations / SQL in repo"; find . -path ./build -prune -o \( -name '*.sql' -o -path '*supabase/migrations*' \) -print 2>/dev/null | head -50
} > "$OUT"
echo "Written $OUT. Now classify each Phase 1A module (full/partial, backend, DB, real vs mock, integrated) manually."
