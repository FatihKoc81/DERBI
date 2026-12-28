#!/usr/bin/env bash
set -euo pipefail
adb shell getprop ro.product.cpu.abilist
adb install DERBI-88.apk
pkg=com.derbi.mobile.test
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')"  = 88
old_uid="$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
old_time="$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
test -n "$old_uid"; test -n "$old_time"
adb install -r DERBI-Test.apk
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')" = 89
test "$old_uid" = "$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
test "$old_time" = "$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1
sleep 25
pid="$(adb shell pidof "$pkg" | tr -d '\r')"; test -n "$pid"
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$pkg|mResumedActivity.*$pkg"
adb exec-out screencap -p > native-gamepad-plus.png
adb logcat --pid="$pid" -d > native-gamepad-plus.log
! grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error' native-gamepad-plus.log
echo "NATIVE TEST 88->89 UPGRADE PASS"

# Exercise a genuinely clean app launch on this disposable CI Android emulator.
adb shell am force-stop "$pkg"
adb shell pm clear "$pkg" | grep -F Success
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1
sleep 25
pid="$(adb shell pidof "$pkg" | tr -d '\r')"; test -n "$pid"
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$pkg|mResumedActivity.*$pkg"
adb exec-out screencap -p > native-graphics-fresh.png
adb logcat --pid="$pid" -d > native-graphics-fresh.log
! grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error' native-graphics-fresh.log
echo "NATIVE FRESH LAUNCH PASS"
