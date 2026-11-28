#!/usr/bin/env bash
# Phase H helper (Android): cold-start time (3 runs), memory snapshot, and crash/ANR scan.
# Network conditions (Wi-Fi / mobile / slow / loss) must be switched manually on the device;
# record API timings by stopwatch or devtools. Usage: ./scripts/perf_measure.sh com.your.app.id
set -u
PKG="${1:?package id}"; ACT=$(adb shell cmd package resolve-activity --brief "$PKG" | tail -1 | tr -d '\r')
echo "Launcher activity: $ACT"
for i in 1 2 3; do
  adb shell am force-stop "$PKG"; sleep 2
  T=$(adb shell am start -W -n "$ACT" | grep -E "TotalTime" | tr -d '\r')
  echo "Cold start run $i: $T ms"
done
sleep 5
echo "--- memory (PSS) ---"; adb shell dumpsys meminfo "$PKG" | grep -E "TOTAL PSS|TOTAL:|Java Heap|Native Heap" | head -5
echo "--- frame stats (janky %) ---"; adb shell dumpsys gfxinfo "$PKG" | grep -E "Total frames|Janky frames" | head -3
echo "--- crash/ANR/exception scan ---"; adb logcat -d | grep -E "FATAL EXCEPTION|ANR in $PKG|Unhandled Exception|E/flutter" | head -30
echo "Record values in the Performance sheet. Repeat memory check after 30 min of use to look for leaks."
