#!/usr/bin/env bash
# Phase N helper: install the release APK on a connected device/emulator, launch it, and
# capture crashes/ANRs from logcat. Needs adb + aapt. This does NOT replace manual end-to-end testing.
# Usage: ./scripts/install_and_smoke.sh path/to/app-release.apk
set -u
APK="${1:?apk}"; command -v adb >/dev/null || { echo "adb not found"; exit 1; }
adb devices | grep -q "device$" || { echo "No device/emulator connected"; exit 1; }
PKG=$(aapt dump badging "$APK" | sed -n "s/.*package: name='\([^']*\)'.*/\1/p" | head -1)
echo "Device: $(adb shell getprop ro.product.model | tr -d '\r') / Android $(adb shell getprop ro.build.version.release | tr -d '\r') (SDK $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
adb logcat -c
adb install -r "$APK" || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $PKG"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 8
PID=$(adb shell pidof "$PKG" | tr -d '\r')
[[ -n "$PID" ]] && echo "PASS: process running (pid $PID)" || echo "FAIL: app not running after launch"
echo "--- crash / ANR scan (last launch) ---"
adb logcat -d | grep -E "FATAL EXCEPTION|ANR in $PKG|AndroidRuntime: |Process: $PKG.*crash" | head -20 || true
echo "--- end ---  (no lines above = no crash captured in this window)"
echo "Permissions granted at install:"; adb shell dumpsys package "$PKG" | grep -E "granted=true" | head -20
echo "NEXT: complete the APK Verification sheet manually (login, tournament, teams, fixtures, results, tables, bracket)."
