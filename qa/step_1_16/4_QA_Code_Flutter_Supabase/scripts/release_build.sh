#!/usr/bin/env bash
# Phase 1A release build for a Flutter project. Run from the Flutter project root.
# Uses existing signing config (android/key.properties). Never prints secrets.
set -euo pipefail
APP_ID="${1:-}"   # optional expected applicationId
echo "== Preconditions =="
[[ -f pubspec.yaml ]] || { echo "Run from Flutter project root"; exit 1; }
grep -E '^version:' pubspec.yaml
if [[ ! -f android/key.properties ]]; then
  echo "WARNING: android/key.properties missing -> release would NOT be properly signed."
  echo "Do not claim a signed release APK. Provide the keystore (outside git) and re-run."
  exit 2
fi
git status --porcelain | grep -q . && echo "NOTE: working tree has uncommitted changes (record in build notes)"
echo "== Quality gates =="
flutter pub get
flutter analyze
flutter test
echo "== Secret scan =="
bash "$(dirname "$0")/secret_scan.sh" .
echo "== Build =="
flutter build apk --release --obfuscate --split-debug-info=build/symbols
APK=build/app/outputs/flutter-apk/app-release.apk
echo "== Verify =="
bash "$(dirname "$0")/verify_apk.sh" "$APK" "$APP_ID"
bash "$(dirname "$0")/secret_scan.sh" . "$APK"
mkdir -p release && cp "$APK" "release/bsp-phase1a-alpha-$(date +%Y%m%d).apk"
echo "Done. NEXT (mandatory, manual): adb install -r the APK and run the Release Gate / APK Verification sheet."
echo "Keep build/symbols for crash de-obfuscation. Do not publish the APK without authorization."
