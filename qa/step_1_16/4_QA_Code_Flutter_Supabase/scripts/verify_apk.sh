#!/usr/bin/env bash
# Verifies a release APK and writes its checksum. Needs Android SDK build-tools (aapt, apksigner).
# Usage: ./scripts/verify_apk.sh build/app/outputs/flutter-apk/app-release.apk com.example.app
set -u
APK="${1:?apk path}"; EXPECTED_ID="${2:-}"
OUT=release; mkdir -p "$OUT"; ok=1
[[ -f "$APK" ]] || { echo "FAIL: APK not found"; exit 1; }
echo "File: $APK"; echo "Size: $(du -h "$APK" | cut -f1)"
unzip -tq "$APK" >/dev/null && echo "PASS: archive not corrupted" || { echo "FAIL: corrupted archive"; ok=0; }
if command -v aapt >/dev/null; then
  BADGE=$(aapt dump badging "$APK")
  PKG=$(sed -n "s/.*package: name='\([^']*\)'.*/\1/p" <<<"$BADGE" | head -1)
  echo "Package: $PKG"
  echo "versionCode/versionName: $(sed -n "s/.*versionCode='\([^']*\)' versionName='\([^']*\)'.*/\1 \/ \2/p" <<<"$BADGE" | head -1)"
  echo "minSdk: $(grep -o "sdkVersion:'[0-9]*'" <<<"$BADGE" | head -1)  targetSdk: $(grep -o "targetSdkVersion:'[0-9]*'" <<<"$BADGE" | head -1)"
  echo "Permissions:"; grep -o "uses-permission: name='[^']*'" <<<"$BADGE" | sed 's/^/  /'
  [[ -z "$EXPECTED_ID" || "$PKG" == "$EXPECTED_ID" ]] && echo "PASS: package id" || { echo "FAIL: package id != $EXPECTED_ID"; ok=0; }
  if aapt dump xmltree "$APK" AndroidManifest.xml | grep -q "debuggable.*=(type 0x12)0xffffffff"; then
    echo "FAIL: APK is debuggable"; ok=0; else echo "PASS: not debuggable"; fi
else echo "SKIP: aapt not found (install Android build-tools)"; fi
if command -v apksigner >/dev/null; then
  if apksigner verify --print-certs "$APK" 2>&1 | tee /tmp/sig.txt | grep -q "Verifies"; then
    echo "PASS: signature verifies"; grep -E "certificate SHA-256" /tmp/sig.txt
    grep -qi "Android Debug" /tmp/sig.txt && { echo "FAIL: signed with DEBUG key"; ok=0; }
  else echo "FAIL/UNSIGNED: signature does not verify"; ok=0; fi
else echo "SKIP: apksigner not found"; fi
SUM=$(sha256sum "$APK" | cut -d' ' -f1)
echo "$SUM  $(basename "$APK")  $(date -u +%Y-%m-%dT%H:%MZ)" >> "$OUT/SHA256SUMS.txt"
echo "SHA-256: $SUM  (appended to $OUT/SHA256SUMS.txt)"
[[ $ok -eq 1 ]] && echo "RESULT: static checks passed (installation + runtime test still REQUIRED)" || echo "RESULT: FAILED"
[[ $ok -eq 1 ]]
