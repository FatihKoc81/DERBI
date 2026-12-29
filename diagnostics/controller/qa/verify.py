import subprocess, time, pathlib, xml.etree.ElementTree as ET, re, base64, os, sys
from pathlib import Path
E=Path("mapper-evidence");E.mkdir(exist_ok=True)
PKG="com.fatihkoc.controller"
def adb(*args,check=True):
    p=subprocess.run(["adb",*args],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,check=False)
    if check and p.returncode: raise RuntimeError((args,p.returncode,p.stdout))
    return p.stdout
def shot(name): (E/(name+".png")).write_bytes(subprocess.check_output(["adb","exec-out","screencap","-p"]))
def dump(name):
    for i in range(4):
        o=adb("shell","am","instrument","-w","-r","com.fatihkoc.controller.qaprobe/.UiProbe")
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
    n=cand[0];rid=n.get("resource-id","");txt=n.get("text","")
    key="clickId" if text==rid else "clickText";value=rid if key=="clickId" else txt
    import shlex
    command="am instrument -w -r -e "+key+" "+shlex.quote(value)+" com.fatihkoc.controller.qaprobe/.UiProbe"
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
    o=adb("shell","am","start","-W","-f","0x14000000","-n",PKG+"/.MainActivity")
    (E/"main-start.txt").write_text(o)
    time.sleep(2)
def logs(name): (E/(name+".txt")).write_text(adb("logcat","-d","-s","Controller","AndroidRuntime",check=False))
def secure(): return adb("shell","settings","get","secure","enabled_accessibility_services")
physical=os.environ.get("PHYSICAL","0")=="1"
# Root is only for the CI emulator to create its disposable kernel uinput
# controller. Do it before recording so adb restart cannot truncate video.
if physical:
    r=adb("root",check=False);adb("wait-for-device")
    if "cannot run as root" in r:raise AssertionError("Phone QA must support actual native HID test")
adb("shell","wm","size","1080x1920" if physical else "1920x1080")
adb("shell","wm","density","160")
adb("install","qa/previous/app.apk" if physical else "qa/current/app.apk");adb("install","qa/probe.apk")
assert PKG+"/" in adb("shell","cmd","package","resolve-activity","--brief","-a","android.intent.action.MAIN","-c","android.intent.category.LEANBACK_LAUNCHER","-p",PKG)
adb("logcat","-c")
launch()
h=wait("home","Erişilebilirlik kapalı");assert has(h,"Eşleme kapalı");shot("listing-home")
tap(h,"Erişilebilirlik ayarlarını aç");r=wait("consent","Controller • Erişilebilirlik izni")
shot("disclosure");tap(r,"android:id/button2");h=wait("declined","Erişilebilirlik kapalı");assert PKG not in secure();shot("declined")
tap(h,"Erişilebilirlik ayarlarını aç");r=wait("consent2","Controller • Erişilebilirlik izni")
tap(r,"android:id/button1")
# Direct setting action if available; otherwise manual instructions plus Settings fallback.
time.sleep(2);r=dump("accepted");shot("accepted")
if has(r,"TV / telefon erişilebilirlik ayarları"):
    tap(r,"android:id/button1");time.sleep(2)
    print("PASS manual accessibility instructions and general Settings fallback")
else:
    a=adb("shell","dumpsys","activity","activities")
    assert re.search(r"(mResumedActivity|topResumedActivity).*settings",a,re.I),a
    print("PASS direct accessibility Settings action")
# Disposable CI emulator only, after affirmative consent. Never applied to user's device.
adb("shell","settings","put","secure","enabled_accessibility_services",PKG+"/.MapperService")
adb("shell","settings","put","secure","accessibility_enabled","1")
launch()
h=wait("ready","Erişilebilirlik açık",90);assert has(h,"Eşleme kapalı")
shot("ready");shot("listing-ready");logs("ready-log")
assert "Accessibility service connected; key filter requested" in (E/"ready-log.txt").read_text()
(E/"accessibility.txt").write_text(adb("shell","dumpsys","accessibility"))
print("PASS actual onServiceConnected callback and ready UI after explicit consent")
# CI-only real evdev/uinput devices: one true gamepad and one TV IR remote receiver.
if physical:
    adb("push","qa/virtual_pad","/data/local/tmp/controller-virtual-pad")
    adb("shell","chmod","755","/data/local/tmp/controller-virtual-pad")
    def start_pad(mode):
        q=subprocess.Popen(["adb","shell","-T","/data/local/tmp/controller-virtual-pad",mode],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1)
        line=q.stdout.readline();assert "READY" in line,line
        return q
    def cmdpad(proc,line):
        proc.stdin.write(line+"\n");proc.stdin.flush();assert "OK" in proc.stdout.readline()
    pad=start_pad("digital");remote=start_pad("remote")
    try:
      time.sleep(4)
      inputs=adb("shell","dumpsys","input")
      (E/"physical-multi-device.txt").write_text(inputs)
      assert "Controller QA USB Controller" in inputs and "MTK Smart TV IR Receiver" in inputs
      # Reproduce 1.0.0: candidate list accepts both physical devices, including IR.
      h=wait("legacy-ready","Erişilebilirlik açık")
      tap(h,"USB / Bluetooth kolunu seç");r=wait("legacy-both","Controller QA USB Controller")
      assert has(r,"MTK Smart TV IR Receiver")
      tap(r,"Controller QA USB Controller");h=wait("legacy-gamepad-selected","Seçili kol: Controller QA USB Controller")
      # Set one legitimate mapping in old version to verify preservation after migration.
      tap(h,"Tuş tanıt ve görev ata");wait("legacy-learn","Tanıtmak istediğiniz kol tuşuna")
      cmdpad(pad,"tap 304")
      r=wait("legacy-mapping","Görev seçin");tap(r,"Ana sayfa");h=wait("legacy-assigned","S304")
      tap(h,"USB / Bluetooth kolunu seç");r=wait("legacy-remote-option","MTK Smart TV IR Receiver")
      tap(r,"MTK Smart TV IR Receiver");h=wait("legacy-ir-selected","Seçili kol: MTK Smart TV IR Receiver")
      tap(h,"Eşlemeyi AÇ / KAPAT");h=wait("legacy-ir-enabled","Eşleme açık");shot("legacy-ir-selected")
      print("PASS reproduced 1.0.0 wrong IR selection; legitimate gamepad assignment exists")
      uid=adb("shell","cmd","package","list","packages","-U",PKG).strip()
      adb("install","-r","qa/current/app.apk")
      assert uid==adb("shell","cmd","package","list","packages","-U",PKG).strip()
      assert "versionCode=2" in adb("shell","dumpsys","package",PKG)
      assert PKG in secure()
      time.sleep(5);launch()
      activity=adb("shell","dumpsys","activity","activities")
      if not re.search(r"(mResumedActivity|topResumedActivity).*"+re.escape(PKG),activity):
          time.sleep(2);launch()
      h=wait("migration-gamepad-found","1 oyun kolu bulundu: Controller QA USB Controller",90)
      assert has(h,"Eşleme kapalı") and has(h,"Seçili kol: Seçilmedi"),ET.tostring(h,encoding="unicode")
      assert not has(h,"Seçili kol: MTK Smart TV IR Receiver")
      shot("migration-remediated")
      tap(h,"USB / Bluetooth kolunu seç");r=wait("current-filtered-list","Controller QA USB Controller")
      assert not has(r,"MTK Smart TV IR Receiver"),ET.tostring(r,encoding="unicode")
      assert has(r,"Yalnız gerçek oyun kolları")
      tap(r,"Controller QA USB Controller");h=wait("actual-gamepad-selected","Seçili kol: Controller QA USB Controller")
      assert has(h,"S304") and has(h,"Ana sayfa"),"Legitimate old mapping lost"
      shot("current-gamepad-selected")
      print("PASS in-place 1.0.0 to exact 1.0.1 upgrade kept UID/grant/valid mapping and cleared invalid IR choice")
      # Ignore the TV remote even when listening, then learn one event from the actual gamepad.
      tap(h,"Tuş testi (atama yapmaz)");wait("test-ready","Test için kol tuşuna")
      cmdpad(remote,"tap 103")
      h=dump("remote-ignored")
      assert has(h,"Test için kol tuşuna") and not has(h,"Sistem filtresi tuşu gördü"),ET.tostring(h,encoding="unicode")
      cmdpad(pad,"tap 304")
      h=wait("actual-gamepad-key-test","Sistem filtresi tuşu gördü")
      assert has(h,"KEYCODE_BUTTON_A") and has(h,"S304")
      shot("gamepad-diagnostic")
      print("PASS actual remote key ignored; physical gamepad key observed")
      tap(h,"Tuş testi (atama yapmaz)");h=wait("test-timeout","10 saniyede tuş olayı alınmadı",30)
      # Existing mapping was preserved; enable it and verify actual Home on emulator.
      tap(h,"Eşlemeyi AÇ / KAPAT");h=wait("mapping-enabled","Eşleme açık")
      cmdpad(pad,"tap 304");time.sleep(3)
      act=adb("shell","dumpsys","activity","activities")
      (E/"after-home.txt").write_text(act)
      assert re.search(r"(mResumedActivity|topResumedActivity).*(launcher|Launcher)",act),act
      launch();h=wait("mapping-active","Eşleme açık");assert has(h,"S304")
      print("PASS migrated valid gamepad Home mapping operates and diagnostic timeout remains honest")
    finally:
      for q in [pad,remote]:
        if q.poll() is None:
          q.stdin.write("quit\n");q.stdin.flush();q.wait(timeout=10)
else:
    print("TV: launcher, accessibility consent and bound service on exact 1.0.1; physical multi-device regression runs on emulator with uinput.")
# Verify revocation via actual UI; scroll to privacy if needed.
h=wait("before-revoke","Erişilebilirlik açık")
if not has(h,"Gizlilik ve izinleri geri çek"):
    adb("shell","input","swipe","500","800","500","300","450");h=dump("revoke-scrolled")
tap(h,"Gizlilik ve izinleri geri çek");r=wait("privacy","Gizlilik ve veri kullanımı");assert any(n.get("resource-id")=="android:id/button3" and n.get("text") for n in r.iter("node"));shot("privacy")
tap(r,"android:id/button1");h=wait("revoked","Erişilebilirlik kapalı");shot("revoked")
assert has(h,"Eşleme kapalı");assert PKG not in secure()
logs("final-log");assert "FATAL EXCEPTION" not in (E/"final-log.txt").read_text() or "Process: "+PKG not in (E/"final-log.txt").read_text()
print("PASS consent withdrawal disabled service and mapping; no Controller crash")

