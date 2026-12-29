#!/usr/bin/env bash
set -euo pipefail
adb shell getprop ro.product.cpu.abilist
# Virtual Vulkan cannot present via this emulator. Validate actual pixels on Mesa GLES.
adb shell wm size 648x1440
adb shell wm density 290
adb shell settings put system screen_off_timeout 1800000
# The disposable emulator has never acknowledged Android's immersive-mode tutorial.
# That system overlay steals KEYCODE_ENTER from the game while the activity reports resumed.
# Mark the emulator-only OS tutorial as read before any app launch; verify actual game focus.
adb shell settings put secure immersive_mode_confirmations confirmed
test "$(adb shell settings get secure immersive_mode_confirmations | tr -d '\r')" = confirmed
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
previous="${DERBI_PREVIOUS_CODE:-89}"
expected="${DERBI_TARGET_CODE:-91}"
adb install "DERBI-$previous.apk"
pkg=com.derbi.mobile.test
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')"  = "$previous"
old_uid="$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
old_time="$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
test -n "$old_uid"; test -n "$old_time"
adb install -r DERBI-Test.apk
test "$(adb shell dumpsys package "$pkg" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1 | tr -d '\r')" = "$expected"
test "$old_uid" = "$(adb shell pm list packages -U "$pkg" | grep "$pkg" | tr -d '\r')"
test "$old_time" = "$(adb shell dumpsys package "$pkg" | grep -m1 'firstInstallTime=' | tr -d '\r')"
adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility"
sleep 25
pid="$(adb shell pidof "$pkg" | tr -d '\r')"; test -n "$pid"
adb shell dumpsys activity activities | grep -E "ResumedActivity.*$pkg|mResumedActivity.*$pkg"
adb exec-out screencap -p > native-gamepad-plus.png
adb logcat --pid="$pid" -d > native-gamepad-plus.log
if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|Parse Error' native-gamepad-plus.log; then exit 1; fi
echo "NATIVE TEST $previous->$expected UPGRADE PASS"

# Exercise a genuinely clean app launch on this disposable CI Android emulator.
adb shell am force-stop "$pkg"
adb shell pm clear "$pkg" | grep -F Success
adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility"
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
wait_for_stage "DERBI_PAD_TARGET page=main"
sleep 8
for i in $(seq 1 20); do
  adb shell dumpsys window | grep -E 'mCurrentFocus|mFocusedApp|mInputMethodTarget|mImeInputTarget' > native-input-focus.log || true
  if grep -E "mCurrentFocus=.*$pkg" native-input-focus.log; then break; fi
  sleep 1
done
cat native-input-focus.log
if ! grep -E "mCurrentFocus=.*$pkg" native-input-focus.log; then
  echo "ANDROID FOCUS BLOCKED: the actual game window is not focused"
  adb exec-out screencap -p > native-match-focus-blocked.png
  exit 1
fi
adb shell dumpsys input | grep -E 'FocusedApplication|FocusedWindow|KeyEvent|Input Device' | head -60 >> native-input-focus.log || true

# Test a normal keyboard/game-controller route on the actual package, including Android
# source IDs. Keep key results separate from touch; touch must never hide a key failure.
key_pass=1
for target in "DERBI_PAD_MENU page=teams" "DERBI_PAD_MENU page=forma" "DERBI_PAD_MENU page=plan" "DERBI_PAD_MATCH_READY kind=friendly"; do
  reached=0
  for cmd in 'keyboard keyevent KEYCODE_ENTER' 'dpad keyevent KEYCODE_DPAD_CENTER' 'gamepad keyevent KEYCODE_BUTTON_A'; do
    echo "ANDROID KEY TEST: $cmd -> $target" | tee -a native-input-focus.log
    adb shell input $cmd || true
    for i in $(seq 1 6); do
      adb logcat -d > native-gamepad-plus.log
      if grep -Fq "$target" native-gamepad-plus.log; then reached=1; break; fi
      if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error' native-gamepad-plus.log; then exit 1; fi
      sleep 2
    done
    [ "$reached" = 0 ] || break
  done
  if [ "$reached" = 0 ]; then key_pass=0; adb exec-out screencap -p > native-match-key-failed.png; break; fi
  sleep 3
done
cp native-gamepad-plus.log native-key-routing.log
echo "NATIVE KEY ROUTING RESULT=$key_pass"
# Independently restart the game and navigate only using ordinary touchscreen input.
adb shell am force-stop "$pkg"
adb logcat -c
adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility,--,--derbi-pad-audit"
wait_for_stage "DERBI_PAD_TARGET page=main"
for page in main teams forma plan; do
  wait_for_stage "DERBI_PAD_TARGET page=$page"
  adb exec-out screencap -p > "native-match-before-$page.png"
  # Convert actual production Button rect/viewport coordinates to the screenshot dimensions.
  # The click is still a genuine Android touchscreen event, never a debug callback.
  read -r x y < <(/usr/bin/python3 - "$page" <<'PY'
import re,sys
from PIL import Image
p=sys.argv[1]
log=open('native-gamepad-plus.log').read()
x,y=map(int,re.findall(r'DERBI_PAD_TARGET page='+p+r' x=(\d+) y=(\d+)',log)[-1])
w,h=Image.open('native-match-before-'+p+'.png').size
assert w>h and 0<x<10000 and 0<y<10000
print(round(w*x/10000),round(h*y/10000))
PY
)
  adb shell input touchscreen tap "$x" "$y"
  case "$page" in
    main) wait_for_stage "DERBI_PAD_MENU page=teams" ;;
    teams) wait_for_stage "DERBI_PAD_MENU page=forma" ;;
    forma) wait_for_stage "DERBI_PAD_MENU page=plan" ;;
    plan) wait_for_stage "DERBI_PAD_MATCH_READY kind=friendly" ;;
  esac
  sleep 3
done
echo "NATIVE TOUCH ROUTING PASS"
sleep 7
# Do not accept the temporary kickoff set during initialization. Wait for the actual match image.
for i in $(seq 1 55); do
  adb logcat -d > native-gamepad-plus.log
  if grep -E 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error|Program linking failed' native-gamepad-plus.log; then exit 1; fi
  if [ "$(grep -Fc 'DERBI_PAD_RESTART kind=kickoff' native-gamepad-plus.log)" -ge 2 ]; then
    adb exec-out screencap -p > native-match-kickoff.png
    if /usr/bin/python3 - <<'PY'
from PIL import Image
im=Image.open('native-match-kickoff.png').convert('RGB')
w,h=im.size
colors=set()
green=0
n=0
for y in range(0,h,6):
    for x in range(0,w,6):
        r,g,b=im.getpixel((x,y))
        colors.add((r,g,b))
        green+=int(g>r*1.25 and g>b*1.13 and g>43)
        n+=1
print("Actual Android match",w,h,"colors",len(colors),"green",round(green/n,3))
assert w>h and len(colors)>280 and green>n*0.22
PY
    then
      echo "NATIVE MATCH START AND FIELD PIXELS OK"
      test "$key_pass" = 1
      exit 0
    fi
  else
    adb shell input tap 500 350
  fi
  sleep 3
done
adb exec-out screencap -p > native-match-timeout.png
exit 1
