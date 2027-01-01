import subprocess, time, pathlib, xml.etree.ElementTree as ET, re, base64, os, sys
from pathlib import Path
E=Path("mapper-evidence");E.mkdir(exist_ok=True)
PKG="com.fatihkoc.fkcontroller"
def adb(*args,check=True):
    p=subprocess.run(["adb",*args],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,check=False)
    if check and p.returncode: raise RuntimeError((args,p.returncode,p.stdout))
    return p.stdout
def shot(name): (E/(name+".png")).write_bytes(subprocess.check_output(["adb","exec-out","screencap","-p"]))
def dump(name):
    for i in range(4):
        o=adb("shell","am","instrument","-w","-r","com.fatihkoc.fkcontroller.qaprobe/.UiProbe")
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
    command="am instrument -w -r -e "+key+" "+shlex.quote(value)+" com.fatihkoc.fkcontroller.qaprobe/.UiProbe"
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
adb("install","qa/current/app.apk");adb("install","qa/probe.apk")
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
# True visual test evidence. ContentDescription is emitted by the same drawing state;
# the captured PNG additionally verifies the actual active face-button pixel color.
def visual_state(root):
    return next((n for n in root.iter("node") if n.get("desc","").startswith("Gamepad görsel testi •")),None)
def wait_visual(name,active,seconds=30):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        root=dump(name);node=visual_state(root)
        if node is not None and active in node.get("desc",""):return root,node
        time.sleep(.5)
    shot(name+"-timeout");logs(name+"-timeout-log");raise AssertionError("Visual state missing: "+active)
def png_pixel(path,x,y):
    import struct,zlib
    raw=Path(path).read_bytes();pos=8;chunks=[]
    while pos<len(raw):
        n=struct.unpack(">I",raw[pos:pos+4])[0];tag=raw[pos+4:pos+8];data=raw[pos+8:pos+8+n];pos+=12+n
        if tag==b"IHDR":w,h,depth,color,_,_,interlace=struct.unpack(">IIBBBBB",data)
        elif tag==b"IDAT":chunks.append(data)
    assert depth==8 and color in [2,6] and interlace==0,(depth,color,interlace)
    channels=3 if color==2 else 4;stride=w*channels;decomp=zlib.decompress(b"".join(chunks));prev=bytearray(stride)
    def paeth(a,b,c):
        v=a+b-c;aa=abs(v-a);bb=abs(v-b);cc=abs(v-c);return a if aa<=bb and aa<=cc else b if bb<=cc else c
    for row in range(y+1):
        k=row*(stride+1);kind=decomp[k];out=bytearray(decomp[k+1:k+1+stride])
        for i in range(stride):
            a=out[i-channels] if i>=channels else 0;b=prev[i];c=prev[i-channels] if i>=channels else 0
            if kind==1:q=a
            elif kind==2:q=b
            elif kind==3:q=(a+b)//2
            elif kind==4:q=paeth(a,b,c)
            else:q=0
            out[i]=(out[i]+q)&255
        prev=out
    return tuple(prev[x*channels:x*channels+3])
def assert_face_pixel(node,name,point,lit):
    l,t,r,b=map(int,re.findall(r"-?\d+",node.get("bounds","")))
    scale=min((r-l)/1000,(b-t)/520);xx=round(l+(r-l-1000*scale)/2+point[0]*scale);yy=round(t+(b-t-520*scale)/2+point[1]*scale)
    rgb=png_pixel(E/(name+".png"),xx,yy);green=all(abs(a-b)<20 for a,b in zip(rgb,(55,234,210)))
    assert green==lit,(name,point,rgb,lit,node.get("bounds"))
def open_visual(h):
    tap(h,"GÖRSEL OYUN KOLU TESTİ")
    r,node=wait_visual("visual-open","Aktif: Yok");assert has(r,"Görsel oyun kolu testi")
    assert has(r,"Eşleme kapalı");shot("visual-neutral");return r,node
def padstart():
    adb("shell","am","start","-W","-f","0x14000000","-n",PKG+"/.PadActivity");time.sleep(2)
def pad_layout(name):
    padstart();r,node=wait_visual(name,"Aktif: Yok");shot(name)
    assert has(r,"FK Controller") and has(r,"Kısayol kilidi: AÇIK") and has(r,"Tuşlar TV'den önce yakalanıyor"),ET.tostring(r)
    l,t,rr,b=map(int,re.findall(r"-?\d+",node.get("bounds","")))
    assert rr-l>=int(0.5*(1920 if not physical else 1080)) and b-t>200,(node.get("bounds"))
    return r
r=pad_layout("pad-home")
assert PKG+"/.PadActivity" in adb("shell","cmd","package","resolve-activity","--brief","-a","android.intent.action.MAIN","-c","android.intent.category.LEANBACK_LAUNCHER","-p",PKG)
tap(r,"Diğer ayarlar ve testler");wait("pad-to-settings","Erişilebilirlik açık")
print("PASS 1.0.1 launcher opens big gamepad main screen; settings reachable")
if physical:
    adb("push","qa/virtual_pad","/data/local/tmp/controller-virtual-pad")
    adb("shell","chmod","755","/data/local/tmp/controller-virtual-pad")
    def start_pad(mode):
        q=subprocess.Popen(["adb","shell","-T","/data/local/tmp/controller-virtual-pad",mode],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1)
        assert "READY" in q.stdout.readline();return q
    def cmdpad(proc,line):
        proc.stdin.write(line+"\n");proc.stdin.flush();assert "OK" in proc.stdout.readline()
    axes=start_pad("axes");buttons=None;virtual=None;remote=None;auxiliary=None
    try:
      time.sleep(4)
      # Single gamepad mapping made before a same-signer reinstall must survive it.
      h=wait("legacy-ready","Erişilebilirlik açık")
      tap(h,"USB / Bluetooth kolunu seç");r=wait("legacy-device","USB Gamepad")
      tap(r,"USB Gamepad");h=wait("legacy-selected","Seçili kol: USB Gamepad")
      tap(h,"Tuş tanıt ve görev ata");wait("legacy-learn","Tanıtmak istediğiniz seçili kol tuşuna")
      cmdpad(axes,"tap 304")
      r=wait("legacy-mapping","Görev seçin");tap(r,"Ana sayfa");h=wait("legacy-assigned","S304")
      uid=adb("shell","cmd","package","list","packages","-U",PKG).strip()
      adb("install","-r","qa/current/app.apk")
      assert uid==adb("shell","cmd","package","list","packages","-U",PKG).strip()
      assert "versionCode=2" in adb("shell","dumpsys","package",PKG)
      assert PKG in secure();time.sleep(5);launch()
      activity=adb("shell","dumpsys","activity","activities")
      if not re.search(r"(mResumedActivity|topResumedActivity).*"+re.escape(PKG),activity):time.sleep(2);launch()
      h=wait("upgrade-kept-mapping","S304",90);assert has(h,"Ana sayfa") and has(h,"Eşleme kapalı")
      print("PASS same-signer FK Controller 1.0.1 reinstall kept UID/grant/valid mapping")
      # Add two same VID/PID-name interfaces: one exposes axes, one buttons only.
      buttons=start_pad("buttons");virtual=start_pad("search");remote=start_pad("btremote");auxiliary=start_pad("auxiliary");time.sleep(4)
      inputs=adb("shell","dumpsys","input");(E/"dual-inputs.txt").write_text(inputs)
      assert inputs.count("USB Gamepad")>=2 and "Virtual Search Gamepad" in inputs
      h=wait("dual-ready","Erişilebilirlik açık");tap(h,"USB / Bluetooth kolunu seç")
      r=wait("dual-chooser","Yalnız gerçek oyun kolları")
      options=[n.get("text","") for n in r.iter("node") if "USB Gamepad • ID " in n.get("text","") and "VID 2064, PID 571" in n.get("text","")]
      assert len(options)==2 and options[0]!=options[1] and not has(r,"Virtual Search Gamepad") and not has(r,"BT_RC833A_B1"),options
      ids=[int(re.search(r"ID (\d+)",x).group(1)) for x in options];assert len(set(ids))==2
      shot("dual-device-chooser")
      tap(r,options[1]);h=wait("second-device-selected","Bağlı oyun kolu: USB Gamepad • ID "+str(ids[1]));shot("second-device-selected")
      print("PASS same USB VID/PID entries preserve distinct runtime IDs; selected second, auxiliary Virtual Search excluded")
      r,node=open_visual(h);assert_face_pixel(node,"visual-neutral",(795,300),False)
      # raw codes/axes panel is open by default; close it, then keep the original isolation checks.
      r=dump("details-open-default");assert has(r,"Ayrıntıyı gizle") and has(r,"Android'in bildirdiği bilinen tuş sayısı"),ET.tostring(r)
      shot("visual-details-open-default");tap(r,"Ayrıntıyı gizle")
      print("PASS raw codes and axes panel open by default")
      # Focus real details control before receiving ambiguous gamepad inputs.
      import shlex
      cmdpad(remote,"tap 105")
      o=adb("shell","am instrument -w -r -e focusText "+shlex.quote("Ham kodlar / ayrıntı")+" com.fatihkoc.fkcontroller.qaprobe/.UiProbe")
      assert "INSTRUMENTATION_RESULT: focused=true" in o,o
      def still_closed(name):
          q=dump(name)
          assert has(q,"Ham kodlar / ayrıntı") and not has(q,"Ayrıntıyı gizle"),ET.tostring(q)
          assert any(n.get("text")=="Ham kodlar / ayrıntı" and n.get("focused")=="true" for n in q.iter("node")),ET.tostring(q)
          return q
      still_closed("details-focused")
      cmdpad(auxiliary,"tap 28");still_closed("same-receiver-unknown-enter")
      adb("shell","input","keyevent","66");still_closed("unidentified-enter")
      # Actual button presses update visual only in foreground, not the app's controls.
      cmdpad(buttons,"key 304 1");r,node=wait_visual("a-pressed","Aktif: A")
      aid=int(re.search(r"ID (\d+)",node.get("desc")).group(1));shot("visual-a-pressed")
      assert_face_pixel(node,"visual-a-pressed",(795,300),True);assert_face_pixel(node,"visual-a-pressed",(850,245),False)
      cmdpad(buttons,"key 304 0");r,node=wait_visual("a-released","Aktif: Yok")
      shot("visual-a-released");assert_face_pixel(node,"visual-a-released",(795,300),False)
      tap(r,"Ham kodlar / ayrıntı");r=wait("raw-a-detail","DOWN • USB Gamepad");assert has(r,"UP • USB Gamepad") and has(r,"KEYCODE_BUTTON_A")
      tap(r,"Ayrıntıyı gizle");still_closed("details-closed")
      # Generic ENTER must not highlight the standardized face A.
      cmdpad(buttons,"key 28 1");r,node=wait_visual("generic-enter","Aktif: Android / diğer giriş")
      shot("visual-other-key");assert_face_pixel(node,"visual-other-key",(795,300),False)
      cmdpad(buttons,"key 28 0");wait_visual("generic-up","Aktif: Yok");still_closed("gamepad-enter-no-click")
      # Another real interface sends motion; it must not inherit the first key.
      cmdpad(axes,"axis 0 22000");r,node=wait_visual("left-axis","Aktif: Sol analog")
      xid=int(re.search(r"ID (\d+)",node.get("desc")).group(1));assert xid!=aid;shot("visual-left-stick")
      assert_face_pixel(node,"visual-left-stick",(795,300),False)
      cmdpad(axes,"axis 0 0");wait_visual("left-rest","Aktif: Yok")
      cmdpad(axes,"axis 2 22000");r,node=wait_visual("right-axis","Sağ analog");shot("visual-right-stick")
      cmdpad(axes,"axis 2 0");wait_visual("right-rest","Aktif: Yok");still_closed("right-axis-no-focus")
      cmdpad(axes,"axis 16 1");r,node=wait_visual("dpad-right","Yön sağ");shot("visual-dpad")
      cmdpad(axes,"axis 16 0");wait_visual("dpad-rest","Aktif: Yok")
      print("PASS actual A DOWN/UP pixels, generic ENTER not A, another runtime source left/right analog + actual HAT dpad visual")
      # Verify an actual trigger axis when reported by Android fixture.
      cmdpad(axes,"axis 10 255");r,node=wait_visual("trigger","L2");shot("visual-trigger")
      cmdpad(axes,"axis 10 0");wait_visual("trigger-rest","Aktif: Yok")
      # Verified exact TV remote still navigates controls and Back returns home.
      cmdpad(remote,"tap 106");r=dump("remote-right")
      assert any(n.get("text")=="Ana ekrana dön" and n.get("focused")=="true" for n in r.iter("node")),ET.tostring(r)
      cmdpad(remote,"tap 105");still_closed("remote-left")
      cmdpad(remote,"tap 28");r=wait("remote-details","Ayrıntıyı gizle")
      assert has(r,"Son 16 oyun kolu tuş basımı") and has(r,"Kod 66") and has(r,"Tarama 28") and has(r,"Kaynak 0x"),ET.tostring(r)
      shot("history-retained")
      cmdpad(remote,"tap 158");h=wait("main-after-remote-back","GÖRSEL OYUN KOLU TESTİ")
      print("PASS generic gamepad Enter, same-receiver keyboard-like Enter, unidentified Enter and right axis cannot navigate focused controls; exact Bluetooth TV remote navigates and returns home; numeric history retained")
      r,node=open_visual(h);adb("shell","input","keyevent","3");time.sleep(2);launch()
      h=wait("launcher-home-no-stale-test","GÖRSEL OYUN KOLU TESTİ");assert has(h,"Eşleme kapalı")
      print("PASS Home then launcher re-entry does not re-open stale visual test")
      # Service one-event diagnostic uses exact device ID; no stored action.
      tap(h,"Hangi koldan geliyor? (atama yapmaz)");wait("all-test","Herhangi bir gerçek oyun kolunun tuşuna")
      cmdpad(buttons,"tap 310");h=wait("all-test-real","Sistem filtresi tuşu gördü")
      assert has(h,"ID "+str(aid)) and has(h,"KEYCODE_BUTTON_L1")
      shot("service-distinct-key")
      print("PASS all-gamepad single event identifies actual interface, no mapping enabled")
      # Exact shortcut guard is independent from persistent mappings; select the key fixture.
      tap(h,"USB / Bluetooth kolunu seç")
      rr=wait("guard-choose","Yalnız gerçek oyun kolları")
      option=next(n.get("text","") for n in rr.iter("node") if "USB Gamepad • ID "+str(aid)+" /" in n.get("text",""))
      tap(rr,option);h=wait("guard-selected","Bağlı oyun kolu: USB Gamepad • ID "+str(aid))
      def reveal(text):
          for i in range(7):
              rr=dump("guard-scroll")
              if has(rr,text):return rr
              adb("shell","input","swipe","500","800","500","250","350")
          raise AssertionError("guard UI not visible: "+text)
      rr=reveal("Kısayol tuşunu öğren")
      tap(rr,"Kısayol tuşunu öğren");wait("guard-listen","yalnız engellenecek")
      cmdpad(buttons,"tap 304");rr=wait("guard-learn","Filtre yakaladı")
      tap(rr,"Öğrenilen tuşu 30 dakika engelle");rr=wait("guard-consent","Geçici kısayol engeli")
      tap(rr,"Engeli başlat");rr=wait("guard-active","30 dakika engellenecek")
      cmdpad(buttons,"tap 305");rr=dump("guard-other")
      # Android maps B to Back on this fixture; it must pass through and may leave the app.
      activity=adb("shell","dumpsys","activity","activities")
      assert "com.google.android.apps.nexuslauncher/.NexusLauncherActivity" in activity,activity
      launch();rr=reveal("30 dakika engellenecek")
      assert not has(rr,"Seçili tuş engellendi")
      cmdpad(buttons,"tap 304");rr=wait("guard-a-blocked","Seçili tuş engellendi")
      tap(rr,"Geçici engeli durdur");rr=wait("guard-stopped","Kısayol engeli kapalı")
      cmdpad(buttons,"tap 304");rr=dump("guard-off")
      assert not has(rr,"Seçili tuş engellendi")
      print("PASS exact opted-in selected button guard, other button unaffected, stop restores normal delivery")
      adb("shell","input","swipe","500","250","500","900","350")
      # 1.0.1 shortcut lock: an app-launch key (KEY_WWW -> EXPLORER) from a real gamepad is taken in the filter.
      launch();h=wait("lock-main","Erişilebilirlik açık");r,node=open_visual(h)
      cmdpad(buttons,"tap 150");time.sleep(2);r,node=wait_visual("lock-explorer-not-delivered","Aktif: Yok")
      assert not has(r,"EXPLORER"),ET.tostring(r)
      assert re.search(r"(mResumedActivity|topResumedActivity).*"+re.escape(PKG+"/.GamepadTestActivity"),adb("shell","dumpsys","activity","activities"))
      tap(r,"Ana ekrana dön");wait("lock-back-main","Eşleme kapalı")
      # 1.0.1 main screen: big gamepad lights the pressed key, correction and task right there.
      padstart()
      h=wait("pad-lock-status","Son engellenen kısayol: EXPLORER");shot("pad-lock-status")
      print("PASS shortcut lock took EXPLORER from the gamepad before the app/TV saw it")
      cmdpad(buttons,"key 304 1");r,node=wait_visual("pad-a-down","Aktif: A");shot("pad-a-down")
      assert_face_pixel(node,"pad-a-down",(780,300),True)
      assert has(r,"Son tuş: A") and has(r,"BUTTON_A"),ET.tostring(r)
      cmdpad(buttons,"key 304 0");r,node=wait_visual("pad-a-up","Aktif: Yok")
      print("PASS main screen big gamepad lights A from the system filter")
      tap(r,"Yanlış tuş mu yandı? Düzelt");r=wait("pad-fix-dialog","Bastığınız tuş hangisi?")
      tap(r,"B tuşu");time.sleep(1)
      cmdpad(buttons,"key 304 1");r,node=wait_visual("pad-a-as-b","Aktif: B");shot("pad-a-as-b")
      assert_face_pixel(node,"pad-a-as-b",(835,245),True);assert_face_pixel(node,"pad-a-as-b",(780,300),False)
      assert has(r,"(düzeltildi)"),ET.tostring(r)
      cmdpad(buttons,"key 304 0");r,node=wait_visual("pad-a-as-b-up","Aktif: Yok")
      print("PASS wrong light corrected on screen: physical A now lights B")
      tap(r,"Bu tuşa görev ver");r=wait("pad-task-dialog","tuşuna görev seçin")
      tap(r,"Ana sayfa");r=wait("pad-task-saved","Görev: Ana sayfa");shot("pad-task-saved")
      launch();wait("pad-task-main","Erişilebilirlik açık")
      cmdpad(buttons,"tap 304");time.sleep(3)
      activity=adb("shell","dumpsys","activity","activities")
      assert "com.google.android.apps.nexuslauncher/.NexusLauncherActivity" in activity,activity
      print("PASS task given on main screen works outside it (A -> Ana sayfa)")
      launch();wait("after-pad-tests","Erişilebilirlik açık")

    finally:
      for q in [axes,buttons,virtual,remote,auxiliary]:
        if q is not None and q.poll() is None:
          q.stdin.write("quit\n");q.stdin.flush();q.wait(timeout=10)
else:
    h=wait("tv-main","Erişilebilirlik açık");r,node=open_visual(h);shot("tv-visual-neutral")
    assert_face_pixel(node,"tv-visual-neutral",(795,300),False)
    tap(r,"Ana ekrana dön");h=wait("tv-main-return","Eşleme kapalı")
    print("PASS exact native Android TV visual screen opens and no false highlights")
# USB helper remains fail-closed without physical receiver (virtual uinput is not USB host).
h=wait("before-usb-diagnostic","Erişilebilirlik açık")
tap(h,"USB ALICI HAM TESTİ")
r=wait("usb-safe-no-receiver","Uyumlu USB alıcı bulunamadı");assert has(r,"USB alıcı ham testi")
assert has(r,"USB Host özelliği:") and has(r,"Host tarafından görünen aygıt:") and has(r,"VID 2064/PID 571:"),ET.tostring(r)
assert any("Android USB izni" in n.get("text","") and n.get("enabled")=="false" for n in r.iter("node")),ET.tostring(r)
tap(r,"USB görünürlüğünü yenile");r=wait("usb-visible-read-only","Uyumlu USB alıcı bulunamadı")
shot("usb-safe-no-receiver");tap(r,"Ana ekrana dön");h=wait("usb-return","Eşleme kapalı")
print("PASS Android native USB diagnostic absent physical receiver, no auto permission or USB claim, normal mapping disabled")
# Verify revocation via actual UI; scroll to privacy if needed.
h=wait("before-revoke","Erişilebilirlik açık")
if not has(h,"Gizlilik ve izinleri geri çek"):
    adb("shell","input","swipe","500","800","500","300","450");h=dump("revoke-scrolled")
tap(h,"Gizlilik ve izinleri geri çek");r=wait("privacy","Gizlilik ve veri kullanımı");assert any(n.get("resource-id")=="android:id/button3" and n.get("text") for n in r.iter("node"));shot("privacy")
tap(r,"android:id/button1");h=wait("revoked","Erişilebilirlik kapalı");shot("revoked")
assert has(h,"Eşleme kapalı");assert PKG not in secure()
logs("final-log");assert "FATAL EXCEPTION" not in (E/"final-log.txt").read_text() or "Process: "+PKG not in (E/"final-log.txt").read_text()
print("PASS consent withdrawal disabled service and mapping; no Controller crash")
# Test package (.test) must install next to the Play package and open on its own.
TPKG=PKG+".test"
adb("install","qa/test/app.apk")
pk=adb("shell","pm","list","packages","com.fatihkoc.fkcontroller")
assert "package:"+PKG+"\n" in pk+"\n" and "package:"+TPKG in pk,pk
adb("shell","am","start","-W","-f","0x14000000","-n",TPKG+"/"+PKG+".MainActivity");time.sleep(3)
t=wait("test-package-home","Erişilebilirlik kapalı");shot("test-package-home")
assert re.search(r"(mResumedActivity|topResumedActivity).*"+re.escape(TPKG+"/"),adb("shell","dumpsys","activity","activities"))
assert "versionCode=2" in adb("shell","dumpsys","package",TPKG)
print("PASS FK Controller Test (.test) installs beside FK Controller and opens")
