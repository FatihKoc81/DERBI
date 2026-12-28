#!/usr/bin/env bash
set -euo pipefail
adb shell getprop ro.product.cpu.abilist
adb install DERBI-89.apk
pkg=com.derbi.mobile.test
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')"  = 89
old_uid="$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
old_time="$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
test -n "$old_uid"; test -n "$old_time"
adb install -r DERBI-Test.apk
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')" = 90
test "$old_uid" = "$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
test "$old_time" = "$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1
sleep 25
pid="$(adb shell pidof "$pkg" | tr -d '\r')"; test -n "$pid"
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$pkg|mResumedActivity.*$pkg"
adb exec-out screencap -p > native-gamepad-plus.png
adb logcat --pid="$pid" -d > native-gamepad-plus.log
if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error' native-gamepad-plus.log; then exit 1; fi
echo "NATIVE TEST 89->90 UPGRADE PASS"

# Exercise a genuinely clean app launch on this disposable CI Android emulator.
adb shell am force-stop "$pkg"
adb shell pm clear "$pkg" | grep -F Success
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1
sleep 25
pid="$(adb shell pidof "$pkg" | tr -d '\r')"; test -n "$pid"
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$pkg|mResumedActivity.*$pkg"
adb exec-out screencap -p > native-graphics-fresh.png
adb logcat --pid="$pid" -d > native-graphics-fresh.log
if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error' native-graphics-fresh.log; then exit 1; fi
echo "NATIVE FRESH LAUNCH PASS"


# Navigate the installed game via normal Android input, exercising actual packaged resources.
adb shell am force-stop "$pkg"
adb logcat -c
adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility,--,--derbi-pad-audit"
wait_for_stage() {
  local stage="$1"
  for i in $(seq 1 70); do
    adb logcat -d > native-gamepad-plus.log
    if grep -Fq "$stage" native-gamepad-plus.log; then return 0; fi
    if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error' native-gamepad-plus.log; then return 1; fi
    sleep 2
  done
  grep -E 'DERBI_PAD|ERROR|FATAL' native-gamepad-plus.log | tail -35
  adb exec-out screencap -p > native-match-timeout.png
  return 1
}
wait_for_stage "DERBI_PAD_MENU page=main"
sleep 5
for target in "DERBI_PAD_MENU page=teams" "DERBI_PAD_MENU page=forma" "DERBI_PAD_MENU page=plan" "DERBI_PAD_MATCH_READY kind=friendly"; do
  adb shell input keyevent KEYCODE_ENTER
  wait_for_stage "$target"
  sleep 3
done
sleep 4
adb shell input tap 500 350
wait_for_stage "DERBI_PAD_RESTART kind=kickoff"
sleep 10
adb exec-out screencap -p > native-match-kickoff.png
adb logcat -d > native-gamepad-plus.log
if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error' native-gamepad-plus.log; then exit 1; fi
echo "NATIVE MATCH START OK"
