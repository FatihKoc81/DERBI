#!/usr/bin/env bash
set -euo pipefail
adb shell getprop ro.product.cpu.abilist
adb install DERBI-80.apk
pkg=com.derbi.mobile.test
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')" = 80
old_uid="$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
old_time="$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
test -n "$old_uid"; test -n "$old_time"
adb install -r DERBI-Test.apk
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')" = 81
test "$old_uid" = "$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
test "$old_time" = "$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1
sleep 25
pid="$(adb shell pidof "$pkg" | tr -d '\r')"; test -n "$pid"
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$pkg|mResumedActivity.*$pkg"
adb exec-out screencap -p > native-gamepad-plus.png
adb logcat --pid="$pid" -d > native-gamepad-plus.log
! grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error' native-gamepad-plus.log
echo "NATIVE TEST 80->81 UPGRADE PASS"
