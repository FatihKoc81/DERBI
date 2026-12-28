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
adb("install","qa/Controller-1.0.0-QA.apk");adb("install","qa/probe.apk")
assert PKG+"/" in adb("shell","cmd","package","resolve-activity","--brief","-a","android.intent.action.MAIN","-c","android.intent.category.LEANBACK_LAUNCHER","-p",PKG)
adb("logcat","-c")
record=None
if physical:
    adb("shell","rm","-f","/sdcard/controller-demo.mp4")
    record=subprocess.Popen(["adb","shell","screenrecord","--time-limit","180","--size","720x1280","/sdcard/controller-demo.mp4"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    import atexit
    def stop_video():
        adb("shell","pkill","-2","screenrecord",check=False)
        try:record.wait(timeout=15)
        except subprocess.TimeoutExpired:record.terminate();record.wait(timeout=10)
        adb("pull","/sdcard/controller-demo.mp4",str(E/"controller-demo.mp4"),check=False)
    atexit.register(stop_video)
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
# CI physical evdev/uinput device; production TV image adb root may be unavailable.
if physical:
    adb("push","qa/virtual_pad","/data/local/tmp/controller-virtual-pad")
    adb("shell","chmod","755","/data/local/tmp/controller-virtual-pad")
    proc=subprocess.Popen(["adb","shell","-T","/data/local/tmp/controller-virtual-pad","digital"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1)
    line=proc.stdout.readline();assert "READY" in line,line
    try:
      time.sleep(4)
      inputs=adb("shell","dumpsys","input")
      (E/"physical-input.txt").write_text(inputs)
      assert "Controller QA USB Controller" in inputs, "Native input not recognized"
      h=wait("ready-with-pad","Erişilebilirlik açık")
      tap(h,"USB / Bluetooth kolunu seç");r=wait("devices","Controller QA USB Controller")
      tap(r,"Controller QA USB Controller");h=wait("selected","Seçili kol: Controller QA USB Controller");shot("selected")
      tap(h,"Tuş testi (atama yapmaz)");h=wait("test-ready","Test için kol tuşuna")
      proc.stdin.write("tap 304\n");proc.stdin.flush();assert "OK" in proc.stdout.readline()
      h=wait("test-captured","Sistem filtresi tuşu gördü");assert has(h,"Henüz atama yok");shot("listing-diagnostic")
      tap(h,"Tuş testi (atama yapmaz)");h=wait("test-timeout","10 saniyede tuş olayı alınmadı",30);shot("test-timeout")
      print("PASS physical diagnostic capture and honest timeout; test did not save mapping")
      tap(h,"Tuş tanıt ve görev ata");h=wait("learn","Tanıtmak istediğiniz kol tuşuna")
      proc.stdin.write("tap 304\n");proc.stdin.flush();assert "OK" in proc.stdout.readline()
      r=wait("action-dialog","Görev seçin");shot("assignment-dialog");tap(r,"Ana sayfa")
      h=wait("assigned","S304");assert has(h,"Ana sayfa");shot("listing-mapping")
      tap(h,"Eşlemeyi AÇ / KAPAT");h=wait("enabled","Eşleme açık");shot("mapping-enabled")
      proc.stdin.write("tap 304\n");proc.stdin.flush();assert "OK" in proc.stdout.readline()
      time.sleep(3);act=adb("shell","dumpsys","activity","activities")
      (E/"after-home.txt").write_text(act)
      assert re.search(r"(mResumedActivity|topResumedActivity).*(launcher|Launcher)",act),act
      print("PASS native InputReader physical emulated key learned, mapped and consumed; real Home launched")
      launch();h=wait("mapping-active","Eşleme açık")
      # Disconnect the QA device before package replacement so no residual
      # virtual Home button event can move the activity out of the foreground.
      proc.stdin.write("quit\n");proc.stdin.flush();proc.wait(timeout=10)
      uid=adb("shell","cmd","package","list","packages","-U",PKG).strip()
      adb("install","-r","qa/Controller-1.0.1-CI-UPGRADE.apk")
      assert uid==adb("shell","cmd","package","list","packages","-U",PKG).strip()
      assert "versionCode=2" in adb("shell","dumpsys","package",PKG)
      assert PKG in secure(),"System removed accessibility grant on upgrade"
      time.sleep(5)
      # A real app tap occurs after Android has finished replacement. If this
      # first post-replacement launch returns to Home, perform one real relaunch.
      launch()
      activity=adb("shell","dumpsys","activity","activities")
      if not re.search(r"(mResumedActivity|topResumedActivity).*"+re.escape(PKG),activity):
          print("First launch did not remain foreground; performing one real relaunch")
          time.sleep(2);launch()
      h=wait("upgrade-preserved","Erişilebilirlik açık",90);assert has(h,"Eşleme açık")
      assert has(h,"S304") and has(h,"Ana sayfa");shot("upgrade-preserved")
      print("PASS same disposable signer in-place upgrade preserved UID and assignment")

    finally:
      if proc.poll() is None:
          proc.stdin.write("quit\n");proc.stdin.flush();proc.wait(timeout=10)
else: print("TV: native service and fallback verified; no claim of physical device input on this image.")
# Verify revocation via actual UI; scroll to privacy if needed.
h=wait("before-revoke","Erişilebilirlik açık")
if not has(h,"Gizlilik ve izinleri geri çek"):
    adb("shell","input","swipe","500","800","500","300","450");h=dump("revoke-scrolled")
tap(h,"Gizlilik ve izinleri geri çek");r=wait("privacy","Gizlilik ve veri kullanımı");assert any(n.get("resource-id")=="android:id/button3" and n.get("text") for n in r.iter("node"));shot("privacy")
tap(r,"android:id/button1");h=wait("revoked","Erişilebilirlik kapalı");shot("revoked")
assert has(h,"Eşleme kapalı");assert PKG not in secure()
logs("final-log");assert "FATAL EXCEPTION" not in (E/"final-log.txt").read_text() or "Process: "+PKG not in (E/"final-log.txt").read_text()
print("PASS consent withdrawal disabled service and mapping; no Controller crash")

