#!/usr/bin/env bash
# Claude: DERBI 97 emulator play test. Installs the test build, opens a friendly match
# by ordinary touch input, plays ~3 minutes with gamepad key events, samples frame rate
# from SurfaceFlinger, takes screenshots. No Play, no signing with user keys.
set -uo pipefail
mkdir -p evidence
E=evidence
pkg=com.derbi.mobile.test
log() { echo "$*" | tee -a $E/summary.txt; }
shot() { adb exec-out screencap -p > "$E/$1.png"; /usr/bin/python3 -c "
from PIL import Image;import sys
im=Image.open(sys.argv[1]).convert('RGB');im.save(sys.argv[2],quality=85)" "$E/$1.png" "$E/$1.jpg" || true; }
alive() { [ -n "$(adb shell pidof $pkg | tr -d '\r')" ]; }
bad() { grep -E 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error|Program linking failed' "$1"; }

adb shell getprop ro.product.cpu.abilist | tee -a $E/summary.txt
adb shell wm size 648x1440
adb shell wm density 290
adb shell settings put system screen_off_timeout 1800000
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
t0=$(date +%s)
if [ -s DERBI-92.apk ]; then
  adb install DERBI-92.apk 2>&1 | tee -a $E/summary.txt
  adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility" >/dev/null
  sleep 25
  old_time="$(adb shell dumpsys package $pkg | grep -m1 'firstInstallTime=' | tr -d '\r')"
  adb shell am force-stop $pkg
  adb install -r DERBI-97-test-debug.apk 2>&1 | tee -a $E/summary.txt
  new_time="$(adb shell dumpsys package $pkg | grep -m1 'firstInstallTime=' | tr -d '\r')"
  if [ -n "$old_time" ] && [ "$old_time" = "$new_time" ]; then log "UPGRADE 92->97 OK (same install, data kept)"; else log "FAIL: upgrade 92->97"; exit 1; fi
else
  adb install DERBI-97-test-debug.apk 2>&1 | tee -a $E/summary.txt
fi
adb shell dumpsys package $pkg | grep -m2 -E 'versionCode|versionName' | tee -a $E/summary.txt
adb logcat -c
adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility,--,--derbi-pad-audit" | tee -a $E/summary.txt
wait_for() {
  for i in $(seq 1 70); do
    adb logcat -d > $E/logcat.txt
    grep -Fq "$1" $E/logcat.txt && return 0
    if bad $E/logcat.txt; then return 1; fi
    sleep 2
  done
  return 1
}

start_app() {
  adb shell am force-stop $pkg; sleep 2; adb logcat -c
  adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility,--,--derbi-pad-audit" >/dev/null
  wait_for "DERBI_PAD_TARGET page=main" || { log "FAIL: main menu not reached ($1)"; shot fail-menu-$1; return 1; }
  sleep 6
}
tap_norm() { # $1=x $2=y in 1/10000 of screen
  adb exec-out screencap -p > $E/tap.png
  read -r x y < <(/usr/bin/python3 -c "
import sys;from PIL import Image
w,h=Image.open('evidence/tap.png').size;print(round(w*int(sys.argv[1])/10000),round(h*int(sys.argv[2])/10000))" "$1" "$2")
  adb shell input touchscreen tap "$x" "$y"
}
last_xy() { /usr/bin/python3 -c "
import re,sys
log=open('evidence/logcat.txt',errors='replace').read()
m=re.findall(sys.argv[1]+r' x=(\d+) y=(\d+)',log);print(*m[-1])" "$1"; }
set_quality() { # $1 = number of taps on GRAFİK button, $2 = tag
  adb logcat -d > $E/logcat.txt
  read -r sx sy < <(last_xy "DERBI_SETTINGS_TARGET")
  tap_norm "$sx" "$sy"
  wait_for "DERBI_PAD_TARGET page=settings" || { log "FAIL: settings not reached"; shot fail-settings-$2; return 1; }
  sleep 4
  read -r zx zy < <(last_xy "DERBI_PAD_TARGET page=settings")
  ky=$(( zy + 3 * 759 ))
  shot settings-$2-before
  for i in $(seq 1 "$1"); do tap_norm "$zx" "$ky"; sleep 3; done
  shot settings-$2-after
  adb shell input keyevent KEYCODE_BACK; sleep 5
  adb logcat -d > $E/logcat.txt
  if ! grep -Fq "DERBI_PAD_MENU page=main" $E/logcat.txt; then adb shell input keyevent KEYCODE_ESCAPE; sleep 4; fi
}
go_match() { # $1 tag
  adb logcat -c
  adb shell am force-stop $pkg; sleep 2
  adb shell am start -W -n "$pkg/com.godot.game.GodotApp" --esa command_line_params "--rendering-method,gl_compatibility,--,--derbi-pad-audit" >/dev/null
  for page in main teams forma plan; do
    wait_for "DERBI_PAD_TARGET page=$page" || { log "FAIL: page $page ($1)"; shot fail-$page-$1; return 1; }
    [ "$page" = main ] && sleep 6
    read -r px py < <(last_xy "DERBI_PAD_TARGET page=$page")
    tap_norm "$px" "$py"
    case "$page" in
      main) nxt="DERBI_PAD_MENU page=teams";; teams) nxt="DERBI_PAD_MENU page=forma";;
      forma) nxt="DERBI_PAD_MENU page=plan";; plan) nxt="DERBI_PAD_MATCH_READY kind=friendly";;
    esac
    wait_for "$nxt" || { log "FAIL: after tap on $page ($1)"; shot fail-tap-$page-$1; return 1; }
    sleep 3
  done
  for i in $(seq 1 60); do
    adb logcat -d > $E/logcat.txt
    if bad $E/logcat.txt; then log "FAIL: error before kickoff ($1)"; shot fail-kickoff-$1; return 1; fi
    if [ "$(grep -Fc 'DERBI_PAD_RESTART kind=kickoff' $E/logcat.txt)" -ge 2 ]; then sleep 2; shot $1-00-kickoff; return 0; fi
    adb shell input tap 500 350
    sleep 3
  done
  log "FAIL: kickoff not reached ($1)"; shot fail-kickoff-$1; return 1
}
play_for() { # $1 seconds $2 tag
  layer=$(adb shell dumpsys SurfaceFlinger --list | tr -d '\r' | grep -i 'SurfaceView' | grep -i 'derbi' | grep -vi 'background' | head -1)
  adb shell dumpsys SurfaceFlinger --timestats -disable >/dev/null 2>&1
  adb shell dumpsys SurfaceFlinger --timestats -clear >/dev/null 2>&1
  adb shell dumpsys SurfaceFlinger --timestats -enable >/dev/null 2>&1
  keys=(KEYCODE_BUTTON_A KEYCODE_BUTTON_X KEYCODE_BUTTON_B KEYCODE_BUTTON_Y KEYCODE_DPAD_RIGHT KEYCODE_DPAD_LEFT KEYCODE_DPAD_UP KEYCODE_DPAD_DOWN KEYCODE_DPAD_RIGHT KEYCODE_BUTTON_A)
  local st=$(date +%s) n=0 crashed=0
  while [ $(( $(date +%s) - st )) -lt "$1" ]; do
    k=${keys[$((n % ${#keys[@]}))]}
    if [[ $k == *DPAD* ]]; then adb shell input gamepad keyevent --longpress "$k" >/dev/null 2>&1; else adb shell input gamepad keyevent "$k" >/dev/null 2>&1; fi
    n=$((n+1))
    el=$(( $(date +%s) - st ))
    for m in 30 60 90 120 150 180; do
      if [ $el -ge $m ] && [ $m -le "$1" ] && [ ! -f "$E/$2-$m.png" ]; then shot $2-$m; fi
    done
    if ! alive; then crashed=1; break; fi
    sleep 1
  done
  adb shell dumpsys SurfaceFlinger --timestats -dump | tr -d '\r' > $E/timestats-$2.txt 2>&1
  adb logcat -d > $E/logcat-$2.txt
  adb shell dumpsys meminfo $pkg | grep -E 'TOTAL PSS' | head -1 | sed "s/^/$2 /" | tee -a $E/summary.txt
  /usr/bin/python3 - "$2" <<'PY' | tee -a evidence/summary.txt
import re,sys
t=open('evidence/timestats-%s.txt'%sys.argv[1],errors='replace').read()
for blk in t.split('layerName = ')[1:]:
    if 'derbi' in blk.split('\n',1)[0].lower():
        tf=re.search(r'totalFrames = (\d+)',blk); af=re.search(r'averageFPS = ([\d.]+)',blk)
        print(sys.argv[1],'TIMESTATS totalFrames',tf and tf.group(1),'averageFPS',af and af.group(1))
PY
  grep -aE 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error|ANR in|Program linking failed' $E/logcat-$2.txt | head -20 > $E/errors-$2.txt || true
  log "$2 PLAYED $(( $(date +%s) - st ))s inputs=$n crashed=$crashed errors=$(wc -l < $E/errors-$2.txt)"
  [ "$crashed" = 0 ] && alive
}

res=0
adb logcat -d > $E/logcat.txt
wait_for "DERBI_PAD_TARGET page=main" || { log "FAIL: first open"; shot fail-first; exit 1; }
sleep 6; shot menu
log "OPEN OK: main menu after $(( $(date +%s) - t0 ))s"
# Pass 1: quality as kept from the 92 install (new installs start DÜŞÜK)
go_match q-default && play_for 150 q-default || res=1
# Pass 2: one tap on GRAFİK, pass 3: one more tap
for pass in q-next1 q-next2; do
  start_app $pass || { res=1; continue; }
  set_quality 1 $pass || { res=1; continue; }
  go_match $pass && play_for 120 $pass || res=1
done
log "RESULT res=$res"
[ "$res" = 0 ] && log "PLAY TEST PASS"
exit $res
