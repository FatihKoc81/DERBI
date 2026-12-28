#!/usr/bin/env bash
set -euxo pipefail
pkg=com.fatihkoc.kolmapper
mkdir -p mapper-evidence
adb logcat -c || true
trap 'adb logcat -d -v threadtime > mapper-evidence/logcat.txt || true; adb shell dumpsys activity services "$pkg" > mapper-evidence/services.txt || true; adb shell dumpsys package "$pkg" > mapper-evidence/package.txt || true' EXIT
adb install diagnostics/f-kol-play/F-KOL-1.1.1-from-bundle.apk | tee mapper-evidence/install.txt
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER -p "$pkg" | tee mapper-evidence/resolve.txt
grep -F "$pkg/" mapper-evidence/resolve.txt
# Emulator only: enable the test accessibility service, never on user's TV.
adb shell am start -W -n "$pkg/.MainActivity"
sleep 3
dump(){ adb shell uiautomator dump /sdcard/mapper.xml >/dev/null; adb pull /sdcard/mapper.xml mapper-evidence/"$1".xml >/dev/null; }
tap(){ local xy; xy=$(python - "$1" "$2" <<'PY'
import xml.etree.ElementTree as E,re,sys
for n in E.parse('mapper-evidence/'+sys.argv[1]+'.xml').iter('node'):
 if sys.argv[2].casefold() in n.get('text','').casefold() or sys.argv[2] == n.get('resource-id',''):
  x,y,X,Y=map(int,re.findall(r'\d+',n.get('bounds')))
  print((x+X)//2,(y+Y)//2);break
else: raise SystemExit('missing UI: '+sys.argv[2])
PY
); adb shell input tap $xy; sleep 1; }
dump home
grep -F 'Erişilebilirlik kapalı' mapper-evidence/home.xml
grep -F 'Eşleme kapalı' mapper-evidence/home.xml
tap home 'Erişilebilirlik ayarlarını aç'
dump consent
grep -F 'F KOL • Erişilebilirlik izni' mapper-evidence/consent.xml
grep -F 'android:id/button2' mapper-evidence/consent.xml
grep -F 'android:id/button1' mapper-evidence/consent.xml
adb exec-out screencap -p > mapper-evidence/disclosure.png
tap consent 'android:id/button2'; dump declined
grep -F 'Erişilebilirlik kapalı' mapper-evidence/declined.xml
tap declined 'Erişilebilirlik ayarlarını aç'; dump consent2
tap consent2 'android:id/button1'
# Confirm the actual consent dialog was dismissed before touching disposable emulator service settings.
sleep 3
dump accepted
adb exec-out screencap -p > mapper-evidence/accepted.png
if grep -Fq 'F KOL • Erişilebilirlik izni' mapper-evidence/accepted.xml; then
  echo "Consent dialog remained on screen; positive click did not complete."
  exit 1
fi
adb shell cmd package resolve-activity --brief -a android.settings.ACCESSIBILITY_SETTINGS | tee mapper-evidence/resolve-accessibility.txt || true
# Only on disposable CI emulator, after affirmative test consent above.
adb shell settings --user 0 put secure enabled_accessibility_services "$pkg/$pkg.MapperService"
adb shell settings --user 0 put secure accessibility_enabled 1
adb shell settings get secure enabled_accessibility_services | tee mapper-evidence/service-setting.txt
adb shell settings get secure accessibility_enabled
adb shell dumpsys accessibility > mapper-evidence/accessibility-before-launch.txt
adb shell am start -W -n "$pkg/.MainActivity"
for i in 1 2 3 4 5; do
  sleep 2
  dump "home-$i"
  if grep -Fq 'Erişilebilirlik açık' "mapper-evidence/home-$i.xml"; then
    cp "mapper-evidence/home-$i.xml" mapper-evidence/home.xml
    break
  fi
done
adb shell dumpsys accessibility > mapper-evidence/accessibility.txt
adb shell dumpsys activity activities > mapper-evidence/activities.txt
adb exec-out screencap -p > mapper-evidence/final-status.png
grep -F 'Erişilebilirlik açık' mapper-evidence/home.xml
adb exec-out screencap -p > mapper-evidence/enabled-home.png
adb shell dumpsys accessibility > mapper-evidence/accessibility.txt
adb shell dumpsys input > mapper-evidence/input.txt
adb exec-out screencap -p > mapper-evidence/home.png
tap home 'USB / Bluetooth kolunu seç'
dump devices
# Learn against a real non-virtual emulated input device if exposed.
python - <<'PY' > mapper-evidence/device-names.txt
import xml.etree.ElementTree as E
for n in E.parse('mapper-evidence/devices.xml').iter('node'):
 s=n.get('text','')
 if '(ID ' in s: print(s)
PY
if [ ! -s mapper-evidence/device-names.txt ]; then echo "No physical-test input devices exposed; service/launch verified only." | tee mapper-evidence/result.txt; exit 0;fi
while IFS= read -r device; do
 tap devices "$device"; dump selected
 tap selected 'Tuş tanıt ve görev ata'
 adb emu event send 1:30:1 0:0:0 >/dev/null || true
 adb emu event send 1:30:0 0:0:0 >/dev/null || true
 sleep 2; dump learn
 if grep -F 'Görev seçin' mapper-evidence/learn.xml; then
   tap learn 'Ana sayfa'; dump assigned
   grep -F 'Ana sayfa' mapper-evidence/assigned.xml
   tap assigned 'Eşlemeyi AÇ / KAPAT'; dump enabled
   grep -F 'Eşleme açık' mapper-evidence/enabled.xml
   adb emu event send 1:30:1 0:0:0 >/dev/null
   adb emu event send 1:30:0 0:0:0 >/dev/null
   sleep 3
   adb shell dumpsys activity activities > mapper-evidence/after-home.txt
   if grep -E 'mResumedActivity.*(launcher|Launcher)' mapper-evidence/after-home.txt; then
      echo "PASS physical-emulated input learned, mapped, consumed, Home opened." | tee mapper-evidence/result.txt
   else
      echo "Physical event learned but Home result not confirmed." | tee mapper-evidence/result.txt
      exit 1
   fi
   exit 0
 fi
 tap learn 'USB / Bluetooth kolunu seç'; dump devices
done < mapper-evidence/device-names.txt
echo 'Native Accessibility startup passed; this emulator did not expose matching physical key event. TCL test required.' | tee mapper-evidence/result.txt
