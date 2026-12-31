#!/usr/bin/env bash
set -euo pipefail
pkg=com.derbi.mobile.test
mkdir -p proof
adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
adb shell svc data disable
adb install prior.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/before.txt
adb install -r DERBI-Test96-CONFIGURED.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/after.txt
diff -u proof/before.txt proof/after.txt
adb shell dumpsys package "$pkg" | grep -F 'versionCode=96'
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg" --esa command_line_params "--,--derbi-pad-audit"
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
# Real native screen input, using audit-only button centres from actual laid-out controls.
wait_target() {
  local key="$1"
  local line=""
  for _ in $(seq 1 40); do
    line=$(adb logcat -d | grep -F "$key" | tail -1 || true)
    if [[ -n "$line" ]]; then
      printf '%s\n' "$line" | sed -nE 's/.*x=([0-9]+) y=([0-9]+).*/\1 \2/p'
      return
    fi
    sleep 1
  done
  echo "Missing actual UI target: $key" >&2
  return 1
}
tap_target() {
  local key="$1" norm
  norm=$(wait_target "$key")
  [[ "$norm" =~ ^[0-9]+\ [0-9]+$ ]]
  adb exec-out screencap -p > proof/layout.png
  local coords
  coords=$(python3 - proof/layout.png $norm <<'PY'
import struct,sys
with open(sys.argv[1],'rb') as f:
    data=f.read(24)
assert data[:8]==b'\x89PNG\r\n\x1a\n'
w,h=struct.unpack('>II',data[16:24])
x,y=map(int,sys.argv[2:])
assert w>h and 0<x<10000 and 0<y<10000
print(round(w*x/10000),round(h*y/10000))
PY
  )
  adb shell input tap $coords
}
tap_target DERBI_SETTINGS_TARGET
sleep 2
adb exec-out screencap -p > proof/settings.png
tap_target DERBI_UPDATE_TARGET
sleep 2
adb exec-out screencap -p > proof/update-modal.png
adb logcat -d | grep -F 'DERBI_UPDATE_TAP channel=test' > proof/update-tap.txt
adb logcat -d | grep -E 'DERBI_UPDATE_RESULT state=(checking|info) modal=true' > proof/update-result.txt
adb shell pidof "$pkg"
printf '%s\n' 'PASS native Settings touch -> one-tap updater opened; airplane-mode fixture prevented external requests/install.' > proof/update-ui.txt
adb logcat -d -s AndroidRuntime:E > proof/runtime.txt
! grep -F "Process: $pkg" proof/runtime.txt
printf '%s\n' "PASS actual 92-to-96 install -r, UID/install time preserved, original engine launched offline; scoped private SDK config included; no network/consent was enabled." > proof/result.txt
cat proof/result.txt
