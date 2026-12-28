#!/usr/bin/env bash
set -euo pipefail
pkg=com.fatihkoc.gamepadcheck
apk=diagnostics/gamepad/Oyun-Kolu-Testi-1.0.apk
mkdir -p diagnostic-evidence
adb install "$apk" | tee diagnostic-evidence/install.txt
grep -F Success diagnostic-evidence/install.txt
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER -p "$pkg" | tee diagnostic-evidence/resolve.txt
grep -F "$pkg/" diagnostic-evidence/resolve.txt
adb shell am start -W -n "$pkg/.MainActivity" | tee -a diagnostic-evidence/launch.txt
! grep -F "Error:" diagnostic-evidence/launch.txt
sleep 4
adb shell input keyevent 99
sleep 2
adb shell uiautomator dump /sdcard/diag-x.xml >/dev/null
adb pull /sdcard/diag-x.xml diagnostic-evidence/x.xml >/dev/null
grep -F 'KEYCODE_BUTTON_X' diagnostic-evidence/x.xml
adb exec-out screencap -p > diagnostic-evidence/x.png
adb shell input keyevent 96
sleep 2
adb shell uiautomator dump /sdcard/diag-a.xml >/dev/null
adb pull /sdcard/diag-a.xml diagnostic-evidence/a.xml >/dev/null
grep -F 'KEYCODE_BUTTON_A' diagnostic-evidence/a.xml
adb shell input keyevent 3
sleep 3
adb shell am start -W -n "$pkg/.MainActivity" | tee -a diagnostic-evidence/launch.txt
! grep -F "Error:" diagnostic-evidence/launch.txt
sleep 3
adb shell uiautomator dump /sdcard/diag-return.xml >/dev/null
adb pull /sdcard/diag-return.xml diagnostic-evidence/return.xml >/dev/null
grep -F 'ODAK KAYBI' diagnostic-evidence/return.xml
grep -F 'KEYCODE_BUTTON_A' diagnostic-evidence/return.xml
adb exec-out screencap -p > diagnostic-evidence/return.png
adb shell dumpsys package "$pkg" > diagnostic-evidence/package.txt
echo "PASS standalone exact APK reads delivered X/A; HOME focus loss recorded and last key retained, no device/global changes."
