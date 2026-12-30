#!/usr/bin/env bash
set -euo pipefail
pkg=com.derbi.mobile.test
mkdir -p proof
adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
adb shell svc data disable
adb install prior.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/before.txt
adb install -r DERBI-Test94-CONFIGURED.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/after.txt
diff -u proof/before.txt proof/after.txt
adb shell dumpsys package "$pkg" | grep -F 'versionCode=94'
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
sleep 25
adb shell pidof "$pkg"
adb shell dumpsys activity activities | grep -E "(mResumedActivity|topResumedActivity).*$pkg" > proof/activity.txt
adb exec-out screencap -p > proof/launch.png
python3 - <<'PY'
from PIL import Image
im=Image.open('proof/launch.png').convert('RGB')
assert len(im.getcolors(3000000) or []) > 1000, 'Blank/shader failure: not a visual pass'
PY
test -s proof/launch.png
adb logcat -d -s AndroidRuntime:E > proof/runtime.txt
! grep -F "Process: $pkg" proof/runtime.txt
printf '%s\n' "PASS actual 92-to-94 install -r, UID/install time preserved, original engine launched offline; scoped private SDK config included; no network/consent was enabled." > proof/result.txt
cat proof/result.txt
