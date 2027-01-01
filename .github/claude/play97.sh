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
if ! wait_for "DERBI_PAD_TARGET page=main"; then log "FAIL: main menu not reached"; shot fail-menu; exit 1; fi
sleep 6
shot menu
log "OPEN OK: main menu after $(( $(date +%s) - t0 ))s"
for page in main teams forma plan; do
  wait_for "DERBI_PAD_TARGET page=$page" || { log "FAIL: page $page"; shot fail-$page; exit 1; }
  adb exec-out screencap -p > $E/tap.png
  read -r x y < <(/usr/bin/python3 - "$page" <<'PY'
import re,sys
from PIL import Image
p=sys.argv[1]
log=open('evidence/logcat.txt',errors='replace').read()
x,y=map(int,re.findall(r'DERBI_PAD_TARGET page='+p+r' x=(\d+) y=(\d+)',log)[-1])
w,h=Image.open('evidence/tap.png').size
print(round(w*x/10000),round(h*y/10000))
PY
)
  adb shell input touchscreen tap "$x" "$y"
  case "$page" in
    main) nxt="DERBI_PAD_MENU page=teams";; teams) nxt="DERBI_PAD_MENU page=forma";;
    forma) nxt="DERBI_PAD_MENU page=plan";; plan) nxt="DERBI_PAD_MATCH_READY kind=friendly";;
  esac
  wait_for "$nxt" || { log "FAIL: after tap on $page"; shot fail-tap-$page; exit 1; }
  sleep 3
done
log "MATCH READY after $(( $(date +%s) - t0 ))s"
started=0
for i in $(seq 1 55); do
  adb logcat -d > $E/logcat.txt
  if bad $E/logcat.txt; then log "FAIL: error before kickoff"; shot fail-kickoff; exit 1; fi
  if [ "$(grep -Fc 'DERBI_PAD_RESTART kind=kickoff' $E/logcat.txt)" -ge 2 ]; then started=1; break; fi
  adb shell input tap 500 350
  sleep 3
done
[ "$started" = 1 ] || { log "FAIL: kickoff not reached"; shot fail-kickoff; exit 1; }
sleep 2
shot play-00-kickoff
pid=$(adb shell pidof $pkg | tr -d '\r')
log "KICKOFF OK pid=$pid"
layer=$(adb shell dumpsys SurfaceFlinger --list | tr -d '\r' | grep -i 'SurfaceView' | grep -i 'derbi' | grep -vi 'background' | head -1)
log "LAYER=$layer"
adb shell dumpsys SurfaceFlinger --timestats -disable >/dev/null 2>&1
adb shell dumpsys SurfaceFlinger --timestats -clear >/dev/null 2>&1
adb shell dumpsys SurfaceFlinger --timestats -enable >/dev/null 2>&1
keys=(KEYCODE_BUTTON_A KEYCODE_BUTTON_X KEYCODE_BUTTON_B KEYCODE_BUTTON_Y KEYCODE_DPAD_RIGHT KEYCODE_DPAD_LEFT KEYCODE_DPAD_UP KEYCODE_DPAD_DOWN KEYCODE_DPAD_RIGHT KEYCODE_BUTTON_A)
play_start=$(date +%s); n=0; crashed=0
: > $E/fps-samples.txt
while [ $(( $(date +%s) - play_start )) -lt 190 ]; do
  k=${keys[$((n % ${#keys[@]}))]}
  if [[ $k == *DPAD* ]]; then adb shell input gamepad keyevent --longpress "$k" >/dev/null 2>&1; else adb shell input gamepad keyevent "$k" >/dev/null 2>&1; fi
  n=$((n+1))
  if (( n % 6 == 0 )) && [ -n "$layer" ]; then
    adb shell dumpsys SurfaceFlinger --latency "$layer" | tr -d '\r' > $E/lat.txt
    /usr/bin/python3 - >> $E/fps-samples.txt <<'PY'
rows=[l.split() for l in open('evidence/lat.txt').read().splitlines()[1:]]
t=[int(r[1]) for r in rows if len(r)==3 and 0<int(r[1])<9e18]
t=sorted(set(t))
if len(t)>10:
    print(round((len(t)-1)/((t[-1]-t[0])/1e9),1))
PY
  fi
  el=$(( $(date +%s) - play_start ))
  for m in 30 60 90 120 150 180; do
    if [ $el -ge $m ] && [ ! -f "$E/play-$m.png" ]; then shot play-$m; fi
  done
  if ! alive; then crashed=1; break; fi
  sleep 1
done
played=$(( $(date +%s) - play_start ))
adb shell dumpsys SurfaceFlinger --timestats -dump | tr -d '\r' > $E/timestats.txt 2>&1
adb logcat -d > $E/logcat.txt
adb shell dumpsys meminfo $pkg | grep -E 'TOTAL PSS|TOTAL:' | head -2 | tee -a $E/summary.txt
adb shell dumpsys gfxinfo $pkg | grep -E 'Total frames|Janky' | tee -a $E/summary.txt
/usr/bin/python3 - <<'PY' | tee -a evidence/summary.txt
import re,statistics
s=[float(x) for x in open('evidence/fps-samples.txt').read().split()]
if s: print('SF_LATENCY_FPS samples=%d median=%.1f min=%.1f max=%.1f'%(len(s),statistics.median(s),min(s),max(s)))
else: print('SF_LATENCY_FPS none')
t=open('evidence/timestats.txt',errors='replace').read()
for blk in t.split('layerName = ')[1:]:
    name=blk.split('\n',1)[0]
    if 'derbi' in name.lower():
        tf=re.search(r'totalFrames = (\d+)',blk); af=re.search(r'averageFPS = ([\d.]+)',blk)
        print('TIMESTATS',name[:80],'totalFrames',tf and tf.group(1),'averageFPS',af and af.group(1))
PY
grep -E 'FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Parse Error|ANR in' $E/logcat.txt | head -20 > $E/errors.txt || true
log "PLAYED ${played}s inputs=$n crashed=$crashed errors=$(wc -l < $E/errors.txt)"
grep -E 'DERBI_PAD_RESTART|GOAL|GOL' $E/logcat.txt | tail -15 >> $E/summary.txt || true
[ "$crashed" = 0 ] || { shot after-crash; exit 1; }
alive || exit 1
log "PLAY TEST PASS"
exit 0
