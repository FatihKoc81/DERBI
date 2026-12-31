import subprocess, time, pathlib, xml.etree.ElementTree as ET, re, base64, os, sys
from pathlib import Path
E=Path("diagnostics-evidence");E.mkdir(exist_ok=True)
PKG="com.fatihkoc.controllerdiagnostics.test"
def adb(*args,check=True):
    p=subprocess.run(["adb",*args],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,check=False)
    if check and p.returncode: raise RuntimeError((args,p.returncode,p.stdout))
    return p.stdout
def shot(name): (E/(name+".png")).write_bytes(subprocess.check_output(["adb","exec-out","screencap","-p"]))
def dump(name):
    for i in range(4):
        o=adb("shell","am","instrument","-w","-r","com.fatihkoc.controllerdiagnostics.qaprobe/.UiProbe")
        m=re.search(r"INSTRUMENTATION_RESULT: xml=([A-Za-z0-9+/=]+)",o)
        if m:break
        time.sleep(1)
    if not m:
        shot(name+"-probe-failed");logs(name+"-probe-log")
        raise AssertionError("Probe failed: "+o)
    b=base64.b64decode(m.group(1));(E/(name+".xml")).write_bytes(b)
    return ET.fromstring(b)
def has(root,text): return any(text.casefold() in n.get("text","").casefold() for n in root.iter("node"))
def tap(root,text):
    cand=[n for n in root.iter("node") if text==n.get("resource-id","")]
    if not cand: cand=[n for n in root.iter("node") if text.casefold() in n.get("text","").casefold() and n.get("resource-id")!="android:id/message"]
    if not cand: raise AssertionError("Missing UI "+text+" "+ET.tostring(root,encoding="unicode"))
    n=min(cand,key=lambda n: len(n.get("text","")));rid=n.get("resource-id","");txt=n.get("text","")
    key="clickId" if text==rid else "clickText";value=rid if key=="clickId" else txt
    import shlex
    command="am instrument -w -r -e "+key+" "+shlex.quote(value)+" com.fatihkoc.controllerdiagnostics.qaprobe/.UiProbe"
    o=adb("shell",command)
    assert "INSTRUMENTATION_RESULT: clicked=true" in o,o
    time.sleep(1)
def wait(name,expect,seconds=45):
    start=time.monotonic()
    while time.monotonic()-start<seconds:
        try:
            r=dump(name)
            if has(r,expect):return r
        except AssertionError:pass
        time.sleep(1)
    shot(name+"-timeout");logs(name+"-timeout-log")
    (E/(name+"-timeout-activity.txt")).write_text(adb("shell","dumpsys","activity","activities"))
    (E/(name+"-timeout-accessibility.txt")).write_text(adb("shell","dumpsys","accessibility"))
    raise AssertionError("No "+expect)
def launch():
    o=adb("shell","am","start","-W","-f","0x14000000","-n",PKG+"/com.fatihkoc.controllerdiagnostics.MainActivity")
    (E/"main-start.txt").write_text(o)
    time.sleep(2)
def logs(name): (E/(name+".txt")).write_text(adb("logcat","-d","-s","Controller","AndroidRuntime",check=False))
physical=os.environ.get("PHYSICAL","0")=="1"
if physical:
    r=adb("root",check=False);adb("wait-for-device")
    if "cannot run as root" in r:raise AssertionError("Phone QA requires actual uinput fixture")
adb("shell","wm","size","1080x1920" if physical else "1920x1080");adb("shell","wm","density","160")
adb("install","qa/current/app.apk");adb("install","qa/probe.apk")
assert PKG+"/" in adb("shell","cmd","package","resolve-activity","--brief","-a","android.intent.action.MAIN","-c","android.intent.category.LEANBACK_LAUNCHER","-p",PKG)
assert PKG+"/" in adb("shell","cmd","package","resolve-activity","--brief","-a","android.intent.action.MAIN","-c","android.intent.category.LAUNCHER","-p",PKG)
assert PKG not in adb("shell","settings","get","secure","enabled_accessibility_services")
adb("logcat","-c")
launch()
h=wait("home","Controller Diagnostics");assert has(h,"Genel tuş eşleme");shot("listing-home")
tap(h,"Yerel tuş açıklamaları");r=wait("explain","BUTTON_A");tap(r,"android:id/button1")
h=wait("home-explain","Controller Diagnostics")
tap(h,"USB ALICI HAM TESTİ");r=wait("usb","USB Host özelliği");assert has(r,"VID 2064/PID 571");shot("listing-usb")
assert has(r,"Uyumlu USB alıcı bulunamadı") or has(r,"USB Host")
tap(r,"Ana ekrana dön");h=wait("usb-return","Controller Diagnostics")
tap(h,"GÖRSEL OYUN KOLU TESTİ");r=wait("visual","Görsel oyun kolu testi");shot("listing-visual")
tap(r,"Ham kodlar / ayrıntı");r=wait("detail","Android henüz oyun kolu olayı bildirmedi.");shot("listing-raw")
# Normal Android BACK returns; Home then launcher relaunch must show dashboard.
adb("shell","input","keyevent","4");h=wait("system-back","Controller Diagnostics")
tap(h,"GÖRSEL OYUN KOLU TESTİ");wait("visual-before-home","Görsel oyun kolu testi")
adb("shell","input","keyevent","3");time.sleep(2);launch();h=wait("system-home-return","Controller Diagnostics");shot("home-relaunch")
assert PKG not in adb("shell","settings","get","secure","enabled_accessibility_services")
tap(h,"T3 BLUETOOTH • 30 DAKİKA TEST");r=wait("t3-no-fixture","T3 Bluetooth • 30 dakika");assert has(r,"Kol seçilmedi") and has(r,"donanım uyku süresi değişmez")
tap(r,"Ana ekrana dön");h=wait("t3-back","Controller Diagnostics")
if physical:
    adb("push","qa/virtual_pad","/data/local/tmp/diagnostics-virtual-pad");adb("shell","chmod","755","/data/local/tmp/diagnostics-virtual-pad")
    def start_pad(mode):
        q=subprocess.Popen(["adb","shell","-T","/data/local/tmp/diagnostics-virtual-pad",mode],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1)
        assert "READY" in q.stdout.readline();return q
    def cmdpad(q,command):
        q.stdin.write(command+"\n");q.stdin.flush();assert "OK" in q.stdout.readline(),command;time.sleep(.5)
    def visual_state(root):return next((n for n in root.iter("node") if n.get("desc","").startswith("Gamepad görsel testi •")),None)
    def wait_visual(name,active,seconds=25):
        end=time.monotonic()+seconds
        while time.monotonic()<end:
            root=dump(name);node=visual_state(root)
            if node is not None and active in node.get("desc",""):return root,node
            time.sleep(.5)
        shot(name+"-timeout");logs(name+"-timeout-log");raise AssertionError("Visual state missing: "+active)
    pad=start_pad("axes");remote=start_pad("remote");t3=start_pad("t3")
    try:
        h=wait("native-inventory","USB Gamepad");assert not has(h,"MTK Smart TV IR Receiver");shot("listing-device")
        tap(h,"USB / Bluetooth oyun kolunu seç");r=wait("device-chooser","USB Gamepad");tap(r,"USB Gamepad")
        h=wait("configured","Seçili giriş: USB Gamepad")
        tap(h,"GÖRSEL OYUN KOLU TESTİ");r=wait("physical-visual","Görsel oyun kolu testi")
        for code,letter in [(304,"A"),(305,"B"),(307,"X"),(308,"Y")]:
            cmdpad(pad,"key %s 1"%code);r,n=wait_visual("physical-"+letter+"-down","Aktif: "+letter);shot("physical-"+letter)
            cmdpad(pad,"key %s 0"%code);wait_visual("physical-"+letter+"-up","Aktif: Yok")
        cmdpad(pad,"axis 0 22000");r,n=wait_visual("physical-axis","Sol analog");shot("physical-axis")
        cmdpad(pad,"axis 0 0");wait_visual("physical-axis-rest","Aktif: Yok")
        cmdpad(pad,"axis 17 -1");r,n=wait_visual("dpad-hat-native","Yön yukarı");assert "Sol analog" not in n.get("desc","");cmdpad(pad,"axis 17 0");wait_visual("dpad-neutral","Aktif: Yok")
        cmdpad(pad,"axis 4 22000");r,n=wait_visual("right-ry-native","Sağ alternatif RX/RY");assert "Sol analog" not in n.get("desc","");cmdpad(pad,"axis 4 0");wait_visual("right-ry-neutral","Aktif: Yok")
        r=dump("compare-start");tap(r,"Girdi karşılaştır");r=wait("compare-dpad-choose","Yön + yukarı");tap(r,"Yön + yukarı");cmdpad(pad,"axis 17 -1");cmdpad(pad,"axis 17 0");r=wait("compare-dpad","AXIS_HAT_Y-");tap(r,"Girdi karşılaştır");r=wait("compare-left-choose","Sol analog yukarı");tap(r,"Sol analog yukarı");cmdpad(pad,"axis 1 -22000");cmdpad(pad,"axis 1 0");r=wait("compare-distinct","FARKLI ANDROID KODU");shot("compare-distinct")
        tap(r,"Girdi karşılaştır");r=wait("compare-repeat-choose","Sol analog yukarı");tap(r,"Sol analog yukarı");cmdpad(pad,"axis 17 -1");cmdpad(pad,"axis 17 0");r=wait("compare-identical","AYNI ANDROID KODU");shot("compare-identical")
        r=dump("physical-before-details");tap(r,"Ham kodlar / ayrıntı");r=wait("physical-raw","Android'in bildirdiği bilinen tuş sayısı");assert has(r,"Tarama") and has(r,"Kaynak");shot("listing-raw-physical")
        cmdpad(remote,"tap 158");h=wait("physical-remote-back","Controller Diagnostics")
        assert PKG not in adb("shell","settings","get","secure","enabled_accessibility_services")
        tap(h,"T3 BLUETOOTH • 30 DAKİKA TEST");r=wait("t3-main","T3 Bluetooth • 30 dakika")
        tap(r,"T3 olarak kullanılacak");r=wait("t3-chooser","T3 Bluetooth Fixture");tap(r,"T3 Bluetooth Fixture")
        r=wait("t3-selected","T3 profili (elle seçildi)")
        tap(r,"Oturum sırasında ekranı açık tut");r=wait("t3-checkbox","T3 profili")
        tap(r,"30 dakikalık oturumu başlat");r=wait("t3-running","Kalan ")
        cmdpad(pad,"key 304 1");cmdpad(pad,"key 304 0")
        r=dump("t3-other-pad-ignored");assert has(r,"Henüz gerçek tuş/eksen")
        cmdpad(t3,"key 304 1");cmdpad(t3,"key 304 0")
        r=wait("t3-real-input","KEYCODE_BUTTON_A")
        t3.stdin.write("quit\n");t3.stdin.flush();t3.wait(timeout=5)
        r=wait("t3-lost","kayıp 1")
        t3=start_pad("t3");r=wait("t3-reconnect","yeniden görüldü 1")
        tap(r,"Oturumu bitir");r=wait("t3-stopped","Kullanıcı durdurdu")
        tap(r,"30 dakikalık oturumu başlat");r=wait("t3-restart","Kalan ")
        adb("shell","input","keyevent","3");time.sleep(2);launch();h=wait("t3-home","Controller Diagnostics")
        tap(h,"T3 BLUETOOTH • 30 DAKİKA TEST");r=wait("t3-no-background","Kol seçilmedi");assert not has(r,"Kalan")
        print("PASS native T3 fixture selection, unrelated pad ignored, real input, disconnect and reconnect, explicit stop, Home no background")
        adb("shell","input","keyevent","4")
        h=wait("before-guard","Controller Diagnostics")
        # Emulator-only controlled accessibility activation. Never part of the application.
        comp=PKG+"/com.fatihkoc.controllerdiagnostics.ShortcutGuardService"
        old=adb("shell","settings","get","secure","enabled_accessibility_services").strip()
        old_enabled=adb("shell","settings","get","secure","accessibility_enabled").strip()
        try:
            adb("shell","settings","put","secure","enabled_accessibility_services",comp)
            adb("shell","settings","put","secure","accessibility_enabled","1")
            tap(h,"KISAYOL ENGELLE / TUŞ ÖĞREN");r=wait("guard-off","Hizmet açık • filtre kapalı")
            tap(r,"Bu geçici filtreyi seçili kol için istiyorum");r=dump("guard-consent")
            tap(r,"Tek tuşu öğren");r=wait("guard-learning","10 saniye içinde")
            cmdpad(pad,"key 304 1");cmdpad(pad,"key 304 0");r=wait("guard-learned","Android filtreye teslim etti");assert has(r,"KEYCODE_BUTTON_A")
            tap(r,"Öğrenilen tuşu 30 dakika etkinleştir");r=wait("guard-active","Etkin 30 dk")
            tap(r,"Ana ekrana dön");h=wait("guard-home","Controller Diagnostics")
            tap(h,"GÖRSEL OYUN KOLU TESTİ");r=wait("guard-visual","Görsel oyun kolu testi")
            cmdpad(pad,"key 304 1");r,n=wait_visual("guard-a-blocked","Aktif: Yok");cmdpad(pad,"key 304 0")
            cmdpad(t3,"key 304 1");cmdpad(t3,"key 304 0")
            cmdpad(pad,"key 305 1");r,n=wait_visual("guard-b-pass","Aktif: B");cmdpad(pad,"key 305 0")
            cmdpad(remote,"tap 158");h=wait("guard-remote-back","Controller Diagnostics")
            tap(h,"KISAYOL ENGELLE / TUŞ ÖĞREN");r=wait("guard-count","engellenen basım 1")
            tap(r,"Filtreyi hemen kapat");r=wait("guard-disabled","filtre kapalı")
            tap(r,"Ana ekrana dön");h=wait("guard-disabled-home","Controller Diagnostics");tap(h,"GÖRSEL OYUN KOLU TESTİ");wait("guard-disabled-visual","Görsel oyun kolu testi")
            cmdpad(pad,"key 304 1");wait_visual("guard-disabled-a","Aktif: A");cmdpad(pad,"key 304 0")
            cmdpad(remote,"tap 158");wait("guard-final-home","Controller Diagnostics")
            print("PASS exact selected gamepad accessibility key learning, A swallowed only while opted-in, other pad and remote untouched, B pass, explicit stop restores A")
        finally:
            if old=="null":adb("shell","settings","delete","secure","enabled_accessibility_services")
            else:adb("shell","settings","put","secure","enabled_accessibility_services",old)
            if old_enabled=="null":adb("shell","settings","delete","secure","accessibility_enabled")
            else:adb("shell","settings","put","secure","accessibility_enabled",old_enabled)
        print("PASS native physical A/B/X/Y edges, analog, source ID/raw codes, IR exclusion and real remote back")
    finally:
        for q in (pad,remote,t3):
            try:q.stdin.write("quit\n");q.stdin.flush();q.wait(timeout=5)
            except Exception:q.terminate()
logs("final-log");assert "FATAL EXCEPTION" not in (E/"final-log.txt").read_text()
print("PASS native UI, foreground-only USB inventory, Back/Home/relaunch, accessibility service default off: "+("phone" if physical else "TV"))
