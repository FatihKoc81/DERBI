#!/usr/bin/env bash
set -euo pipefail
PKG=com.derbi.mobile.test
mkdir -p tv-evidence
adb shell pm list features | tee tv-evidence/features.txt
grep -q 'android.software.leanback' tv-evidence/features.txt
adb shell getprop ro.build.version.sdk | tee tv-evidence/sdk.txt
adb shell getprop ro.product.cpu.abilist | tee tv-evidence/abi.txt
adb install -g DERBI-Test.apk | tee tv-evidence/install.txt
grep -q Success tv-evidence/install.txt
adb shell dumpsys package "$PKG" > tv-evidence/package.txt
grep -q 'versionCode=85' tv-evidence/package.txt
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER -p "$PKG" | tee tv-evidence/resolve.txt
grep -q "$PKG/" tv-evidence/resolve.txt
adb shell cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER > tv-evidence/tv-launcher-app-list.txt
grep -q "$PKG/" tv-evidence/tv-launcher-app-list.txt
echo "ANDROID TV LEANBACK PACKAGE RESOLUTION PASS"

# Stock Android TV Home should list the new banner, not merely open app via Settings.
adb shell input keyevent KEYCODE_HOME
sleep 8
adb exec-out screencap -p > tv-evidence/tv-home.png
label_found=false
for attempt in 1 2 3; do
  adb shell uiautomator dump /sdcard/derbi-tv-apps.xml >/dev/null 2>&1 || true
  adb pull /sdcard/derbi-tv-apps.xml "tv-evidence/tv-apps-$attempt.xml" >/dev/null 2>&1 || true
  if test -s "tv-evidence/tv-apps-$attempt.xml" && python3 -c 'import sys,unicodedata; s=unicodedata.normalize("NFKD",open(sys.argv[1]).read()).casefold().replace("\u0307",""); assert "derbi" in s' "tv-evidence/tv-apps-$attempt.xml"; then
    label_found=true
    adb exec-out screencap -p > tv-evidence/tv-home-visible-derbi.png
    break
  fi
  if [[ "$attempt" == 1 ]]; then
    adb shell input keyevent 284 || true
    adb shell am start -a android.intent.action.ALL_APPS >/dev/null 2>&1 || true
  else
    adb shell input keyevent KEYCODE_DPAD_DOWN || true
    adb shell input keyevent KEYCODE_DPAD_RIGHT || true
  fi
  sleep 4
done
echo "TV home visible label: $label_found" | tee tv-evidence/launcher-label.txt

# Launch through TV-specific intent instead of app settings, and exercise real D-pad navigation.
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER -p "$PKG" | tee tv-evidence/tv-start.txt
sleep 28
pid="$(adb shell pidof "$PKG" | tr -d '\r')"
test -n "$pid"
adb shell dumpsys activity activities | grep -E 'ResumedActivity.*com.derbi.mobile.test|topResumedActivity.*com.derbi.mobile.test' | tee tv-evidence/resumed.txt
adb exec-out screencap -p > tv-evidence/game-home.png
# Starting on Hızlı Maç, three right presses reach Penaltılar, Down reaches Ayarlar.
for k in KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT KEYCODE_DPAD_DOWN KEYCODE_DPAD_CENTER; do
  adb shell input keyevent "$k"
  sleep .5
done
sleep 4
adb exec-out screencap -p > tv-evidence/game-settings.png
tesseract tv-evidence/game-settings.png stdout --psm 11 -l tur+eng 2>/dev/null | tee tv-evidence/settings-ocr.txt
python3 - <<'PY'
import re, unicodedata
s=unicodedata.normalize("NFKD",open("tv-evidence/settings-ocr.txt").read()).casefold()
s="".join(c for c in s if not unicodedata.combining(c))
assert "grafik" in s or "kol duzeni" in s or "kare hizi" in s, s
assert "dusuk" in s, "fresh Low quality did not appear in TV settings screenshot"
print("TV REAL D-PAD SETTINGS AND FRESH LOW PASS")
PY
adb logcat --pid="$pid" -d > tv-evidence/game-logcat.txt
! grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error|Shader compilation failed' tv-evidence/game-logcat.txt
echo "ANDROID TV LAUNCH, GAMEPAD NAVIGATION AND SETTINGS PASS"
