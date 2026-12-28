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
grep -q 'versionCode=88' tv-evidence/package.txt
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

# Real stock launcher tile must be visible, then select it with remote D-pad.
test "$label_found" = true
focused=false
for i in $(seq 1 7); do
  adb shell uiautomator dump /sdcard/derbi-tv-focus.xml >/dev/null 2>&1 || true
  adb pull /sdcard/derbi-tv-focus.xml "tv-evidence/tv-focus-$i.xml" >/dev/null 2>&1 || true
  if python3 - "tv-evidence/tv-focus-$i.xml" <<'PY'
import sys,xml.etree.ElementTree as E,unicodedata
try:r=E.parse(sys.argv[1]).getroot()
except Exception:raise SystemExit(1)
def norm(x):return ''.join(c for c in unicodedata.normalize('NFKD',x).casefold() if not unicodedata.combining(c)).replace("ı","i")
for n in r.iter('node'):
    if n.get('focused')=='true':
        if any('derbi' in norm(str(c.attrib)) for c in n.iter('node')): raise SystemExit(0)
raise SystemExit(1)
PY
  then
    focused=true
    adb exec-out screencap -p > tv-evidence/tv-home-focused-derbi.png
    break
  fi
  adb shell input dpad keyevent KEYCODE_DPAD_DOWN
  sleep 2
done
test "$focused" = true
adb logcat -c
adb shell input dpad keyevent KEYCODE_DPAD_CENTER
# First verify stock launcher tile really starts exact APK (normal renderer).
sleep 12
adb shell dumpsys activity activities > tv-evidence/stock-normal-activity.txt
grep -F "$PKG" tv-evidence/stock-normal-activity.txt
adb logcat -d > tv-evidence/stock-normal-renderer-log.txt
grep -F 'Android TV Vulkan capability present; project renderer retained' tv-evidence/stock-normal-renderer-log.txt
# Stock virtual Vulkan has known QueuePresentKHR error 5. Exercise the exact
# same APK's supported GL path separately with explicit test-only override,
# without asserting that normal Vulkan on this virtual device rendered.
adb shell am force-stop "$PKG"
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER -p "$PKG" --esa command_line_params '--rendering-method,gl_compatibility,--,--derbi-pad-audit' | tee tv-evidence/tv-start.txt

ready=false
for i in $(seq 1 18); do
  sleep 4
  adb exec-out screencap -p > tv-evidence/game-home.png
  if python3 - <<'PY'
from PIL import Image, ImageChops, ImageStat
p='tv-evidence/game-home.png'
ref=Image.open('visual-reference/visual-1920x1080/clean.png').convert('RGB')
im=Image.open(p).convert('RGB')
assert im.size == ref.size,(im.size,ref.size)
# Real hardware-rendered static art in main logo and the bottom nav; not
# OCR of stylized bitmap labels. Exclude team/version and active focus ring.
for box in [(0,210,1920,530),(500,520,1800,900)]:
    d=ImageChops.difference(im.crop(box).resize((64,32)),ref.crop(box).resize((64,32)))
    mae=sum(ImageStat.Stat(d).mean)/3
    print("Actual TV vs exact source art mean absolute difference",mae)
    assert mae < 6,mae
print("Full actual home art rendered, not a black or splash screen.")
PY
  then ready=true;break;fi
done
adb logcat -d > tv-evidence/normal-launch-logcat.txt
grep -F 'TV explicit renderer override retained' tv-evidence/normal-launch-logcat.txt
test "$ready" = true
echo "TV STOCK TILE STARTS PACKAGE AND SEPARATE GL PATH HOME VISUAL PASS"

# Continue from same real GL-rendered Android TV activity with native D-pad.
ready=false
for i in $(seq 1 24); do
  sleep 4
  if adb logcat -d | grep -F 'DERBI_PAD_MENU page=main' > /dev/null; then ready=true;break;fi
done
test "$ready" = true
sleep 4
for k in KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT KEYCODE_DPAD_DOWN KEYCODE_DPAD_CENTER; do
  adb shell input dpad keyevent "$k"
  sleep 1
done
ready=false
for i in $(seq 1 12); do
  sleep 3
  if adb logcat -d | grep -F 'DERBI_PAD_MENU page=settings' > /dev/null; then ready=true;break;fi
done
adb exec-out screencap -p > tv-evidence/game-settings.png
adb logcat -d > tv-evidence/game-logcat.txt
test "$ready" = true
tesseract tv-evidence/game-settings.png stdout --psm 11 -l tur+eng 2>/dev/null | tee tv-evidence/settings-ocr.txt
python3 - <<'PY'
import unicodedata
s=unicodedata.normalize("NFKD",open("tv-evidence/settings-ocr.txt").read()).casefold()
s="".join(c for c in s if not unicodedata.combining(c)).replace("ı","i")
assert "grafik" in s or "kol duzeni" in s or "kare hizi" in s,s
assert "dusuk" in s,"fresh Low quality did not appear in TV settings screenshot"
print("TV REAL D-PAD SETTINGS AND FRESH LOW PASS")
PY
! grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error|Shader compilation failed' tv-evidence/game-logcat.txt
echo "ANDROID TV LAUNCH, GAMEPAD NAVIGATION AND SETTINGS PASS"
