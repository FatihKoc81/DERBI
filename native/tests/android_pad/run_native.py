#!/usr/bin/env python3
"""Ephemeral Android emulator: registered native HID, hybrid KEYBOARD-source InputManager events,
real DERBİ menus, kickoff pass, sprint, and penalties. Never run on a personal device."""
import pathlib,re,subprocess,sys,time
PKG="com.derbi.mobile.test"
EV=pathlib.Path(sys.argv[1]); EV.mkdir(parents=True,exist_ok=True)

def run(*args,timeout=60,check=True):
    return subprocess.run(args,check=check,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=timeout)
def adb(*args,timeout=60,check=True):
    return run("adb",*args,timeout=timeout,check=check)
def log(name=None):
    pid=adb("shell","pidof",PKG).stdout.decode().strip().split()[0]
    s=adb("logcat","-d","--pid="+pid,timeout=35).stdout.decode("utf-8","replace")
    if name: (EV/name).write_text(s)
    return s
def wait_text(marker,timeout=120,count=1):
    end=time.monotonic()+timeout
    while time.monotonic()<end:
        try:
            s=log()
            if s.count(marker)>=count:return s
        except (subprocess.CalledProcessError,IndexError): pass
        time.sleep(1.5)
    s=log("failure.log")
    raise AssertionError("Missing live audit marker: "+marker+" count="+str(count))
def screenshot(name): (EV/(name+".png")).write_bytes(adb("exec-out","screencap","-p").stdout)
def assert_actions(s,label):
    lines=[x for x in s.splitlines() if ("DERBI_PAD_EVENT" in x and "pressed=true" in x) or "DERBI_PAD_AXIS" in x]
    acts=set()
    for l in lines:
        if "DERBI_PAD_AXIS" in l:
            v=re.search(r"value=([-0-9.]+)",l)
            if v and float(v.group(1))<0.3:continue
        val=l.rsplit("actions=",1)[-1].strip()
        acts.update(val.split(","))
    expected={"pass_ball","shoot","lob","through_ball","switch_player","sprint","finesse","skill","pause","camera","move_left","move_right","move_up","move_down","ui_accept","ui_cancel"}
    assert expected<=acts,(label,sorted(expected-acts),sorted(acts))
    print("PASS",label,"real Android gamepad InputMap",sorted(expected),flush=True)
def launch():
    adb("shell","am","force-stop",PKG)
    adb("logcat","-c")
    out=adb("shell","am","start","-W","-n",PKG+"/com.godot.game.GodotApp","--esa","command_line_params","--rendering-method,gl_compatibility,--,--derbi-pad-audit",timeout=120).stdout
    (EV/"launch.txt").write_bytes(out)
    wait_text("DERBI_PAD_MENU page=main",120)

adb("root",check=False,timeout=40)
adb("wait-for-device",timeout=60)
assert "uid=0" in adb("shell","id").stdout.decode(),"native HID only disposable userdebug emulator"
adb("install","-g","DERBI-Test.apk",timeout=180)
adb("push","pad-fixture/virtual-pad","/data/local/tmp/derbi-virtual-pad")
adb("shell","chmod","755","/data/local/tmp/derbi-virtual-pad")
adb("install","-r","pad-fixture/pad-fixture.apk",timeout=120)
stderr=open(EV/"virtual-pad-stderr.txt","w")
pad=subprocess.Popen(["adb","shell","-T","/data/local/tmp/derbi-virtual-pad"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=stderr,text=True,bufsize=1)
try:
    hello=pad.stdout.readline().strip()
    assert hello.startswith("READY DERBI QA USB Controller"),hello
    time.sleep(4)
    s=adb("shell","dumpsys","input").stdout.decode("utf-8","replace")
    (EV/"android-input-devices.txt").write_text(s)
    assert "DERBI QA USB Controller" in s
    print("PASS real Android InputReader registered native HID",flush=True)
    def cmd(line,delay=.45):
        pad.stdin.write(line+"\n");pad.stdin.flush()
        assert pad.stdout.readline().strip()=="OK",line
        time.sleep(delay)
    def tap(code,delay=.7):cmd("tap "+str(code),delay)
    def axis(code,v,delay=.45):cmd("axis "+str(code)+" "+str(v),delay)
    def native_match_fixture(digital=False):
        adb("shell","am","force-stop",PKG);adb("logcat","-c")
        adb("shell","am","start","-W","-n",PKG+"/com.godot.game.GodotApp","--esa","command_line_params","--rendering-method,gl_compatibility,--script,res://scripts/native_match_chords_test.gd,--,--derbi-pad-audit",timeout=120)
        for action,code in [("pass_ball",304),("through_ball",308),("lob",305),("shoot",307)]:
            wait_text("NATIVE MATCH FIXTURE READY "+action,120)
            cmd("key "+str(code)+" 1",.55);cmd("key "+str(code)+" 0",.55)
        wait_text("NATIVE MATCH FIXTURE READY defensive_chord",40)
        cmd("key 304 1",.03);cmd("key 307 1",.25)
        wait_text("NATIVE MATCH FIXTURE PASS real A+X defensive pressure",35)
        cmd("key 304 0",.15);cmd("key 307 0",.35)
        def trigger(left,on,delay=.05):
            if digital:cmd("key "+str(312 if left else 313)+" "+str(int(on)),delay)
            else:axis(2 if left else 5,255 if on else 0,delay)
        for left in [True,False]:
            wait_text("NATIVE MATCH FIXTURE READY "+("left_feint" if left else "right_feint"),45)
            trigger(left,True,.25)
            wait_text("NATIVE MATCH FIXTURE PASS actual "+("left_feint" if left else "right_feint")+" animation and direction",35)
            wait_text("NATIVE MATCH FIXTURE PASS actual held trigger protection",35,count=1 if left else 2)
            trigger(left,False,.35)
        for stage in ["chip","bicycle"]:
            wait_text("NATIVE MATCH FIXTURE READY special_"+stage,45)
            trigger(False,True,.04);cmd("key 307 1",.25)
            wait_text("NATIVE MATCH FIXTURE PASS actual special "+stage+" animation and shot velocity",35)
            cmd("key 307 0",.10);trigger(False,False,.25)
        # Script exits on success, so use complete native logcat instead of PID filter.
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            h=adb("logcat","-d",timeout=40).stdout.decode("utf-8","replace")
            if "NATIVE MATCH CHORDS ALL PASS" in h:break
            time.sleep(.5)
        (EV/("native-match-chords-"+("digital" if digital else "analog")+".log")).write_text(h)
        assert "NATIVE MATCH CHORDS ALL PASS" in h and "NATIVE MATCH FIXTURE FAIL" not in h,h[-4000:]
        print("PASS actual native "+("digital" if digital else "analog")+" gamepad match chords, individual actions and special trajectories",flush=True)
    def hybrid(keys,source="keyboard"):
        a=adb("shell","am","instrument","-w","-r","-e","source",source,"-e","keys",",".join(map(str,keys)),"com.derbi.padfixture/.DerbiPadInstrumentation",timeout=180)
        print(a.stdout.decode("utf-8","replace"),flush=True)
        s=a.stdout.decode("utf-8","replace")
        for key in keys:
            assert f"key={key} down=true up=true" in s, ("Android system injection failed",key,s)
        return a.stdout
    launch()
    screenshot("native-main")
    tap(304); wait_text("DERBI_PAD_MENU page=teams")
    screenshot("native-teams")
    cmd("key 305 1",1.2);cmd("key 305 0");wait_text("DERBI_PAD_MENU page=main",count=2)
    tap(304);wait_text("DERBI_PAD_MENU page=teams",count=2)
    tap(304);wait_text("DERBI_PAD_MENU page=forma")
    tap(304);wait_text("DERBI_PAD_MENU page=plan")
    tap(304);wait_text("DERBI_PAD_MATCH_READY kind=friendly",120)
    screenshot("native-match-intro")
    time.sleep(2.0)
    for i in range(8):
        cmd("key 304 1",.6);cmd("key 304 0",1.0)
        if "DERBI_PAD_RESTART_INPUT action=pass_ball kind=kickoff" in log():break
    wait_text("DERBI_PAD_RESTART_INPUT action=pass_ball kind=kickoff",35)
    wait_text("DERBI_PAD_EXEC pass_ball",35)
    print("PASS real physical A executes actual kickoff pass, not timeout",flush=True)
    # Hold registered physical analog and RB together while actual player accelerates.
    axis(0,23000)
    cmd("key 311 1",2.5);cmd("key 311 0")
    axis(0,0)
    wait_text("DERBI_PAD_EXEC sprint active movement",30)
    screenshot("native-match-sprint")
    print("PASS physical RB and analog execute actual match sprint",flush=True)
    # Native physical key and hat/trigger events, including standard shoulder and face buttons.
    for code in [304,305,307,308,310,311,312,313,314,315,317,318]:tap(code)
    for code,v in [(16,-1),(16,1),(17,-1),(17,1)]:axis(code,v);axis(code,0)
    for code in [2,5]:axis(code,255);axis(code,0)
    physical=log("native-physical.log")
    assert_actions(physical,"physical HID")
    # Real penalty game: D-pad selects Penaltılar; A navigates; X triggers actual shot.
    launch()
    for i in range(3):axis(16,1);axis(16,0)
    tap(304);wait_text("DERBI_PAD_MENU page=teams")
    tap(304);wait_text("DERBI_PAD_MENU page=forma")
    tap(304);wait_text("DERBI_PAD_MATCH_READY kind=penalties",120)
    time.sleep(2)
    tap(304)
    wait_text("DERBI_PAD_RESTART kind=penalty team=0",75)
    for i in range(8):
        cmd("key 307 1",.7);cmd("key 307 0",1.0)
        if "DERBI_PAD_RESTART_INPUT action=shoot kind=penalty" in log():break
    wait_text("DERBI_PAD_RESTART_INPUT action=shoot kind=penalty",35)
    wait_text("DERBI_PAD_EXEC shoot",35)
    wait_text("DERBI_PAD_EXEC shot recorded",35)
    screenshot("native-penalty-shot")
    log("native-penalty.log")
    print("PASS physical X actually executes penalty shot (explicit press, recorded shot)",flush=True)
    native_match_fixture(False)
    # The physical HID test above used Android InputReader/OS dispatch.
    # For hybrid-only source mismatch, Android InputDispatcher rewrites injected
    # device IDs. The internal, same-signed fixture dispatches Android KeyEvents
    # through the actual target Activity UI thread with the existing registered ID.
    adb("shell","am","force-stop",PKG)
    adb("logcat","-c")
    # Replace the analog/HAT fixture with a distinct real registered device
    # that has only digital D-pad and L2/R2 keys (no trigger/HAT axes).
    pad.stdin.write("quit\n");pad.stdin.flush();pad.wait(timeout=8)
    time.sleep(2)
    pad=subprocess.Popen(["adb","shell","-T","/data/local/tmp/derbi-virtual-pad","digital"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=stderr,text=True,bufsize=1)
    assert pad.stdout.readline().strip().startswith("READY DERBI QA USB Controller")
    time.sleep(4)
    (EV/"android-digital-input-devices.txt").write_bytes(adb("shell","dumpsys","input").stdout)
    # Real digital-only native physical device in actual match first.
    launch();wait_text("DERBI_PAD_FALLBACK_EXTENDED")
    tap(304);wait_text("DERBI_PAD_MENU page=teams")
    tap(304);wait_text("DERBI_PAD_MENU page=forma")
    tap(304);wait_text("DERBI_PAD_MENU page=plan")
    tap(304);wait_text("DERBI_PAD_MATCH_READY kind=friendly",120)
    for code in [304,305,307,308,310,311,312,313,314,315,317,318,103,108,105,106]:tap(code)
    physical_digital=log("native-digital-physical.log")
    assert_actions(physical_digital,"real digital-only HID physical keys")
    native_match_fixture(True)
    adb("shell","am","force-stop",PKG)
    adb("logcat","-c")
    # A -> teams, B -> home, then navigate to actual match. The repeated
    # A entries ensure subsequent actions are audited during real gameplay,
    # rather than the menu consuming D-pad/Cancel before autoload _input.
    keys=[96,97,96,96,96,96,96,97,99,100,102,103,104,105,106,107,108,109,19,20,21,22]
    result=hybrid(keys)
    (EV/"hybrid-native-dispatch.txt").write_bytes(result)
    h=adb("logcat","-d",timeout=40).stdout.decode("utf-8","replace")
    (EV/"native-hybrid.log").write_text(h)
    routes=[tuple(map(int,m.groups())) for m in re.finditer(r"DERBIPadRoute.*?device=(\d+) key=(\d+) canonical=(\d+) originalSource=(\d+) normalizedSource=(\d+) action=(\d+)",h)]
    for key in keys:
        for action in (0,1):
            assert any(k==key and src==257 and dst==1025 and a==action for d,k,c,src,dst,a in routes),("hybrid key not routed",key,action)
    assert len({d for d,k,c,src,dst,a in routes if src==257})==1,"controller identity changed"
    assert "DERBI_PAD_MENU page=teams" in h and "DERBI_PAD_MATCH_READY kind=friendly" in h,"hybrid A did not navigate actual match"
    assert_actions(h,"hybrid keyboard-stamped registered Android pad through target Activity")
    # True registered digital controller, actual foreground Activity dispatch,
    # TV-consumer-looking keycodes carried on known hardware gamepad scans.
    # Android system-intercepted shortcuts are outside the app's reach.
    adb("shell","am","force-stop",PKG);adb("logcat","-c")
    a=adb("shell","am","instrument","-w","-r","-e","source","keyboard","-e","keys","256:304,257:305,23:315,23:314","com.derbi.padfixture/.DerbiPadInstrumentation",timeout=120)
    out=a.stdout.decode("utf-8","replace")
    assert "key=256 down=true up=true scan=304" in out and "key=257 down=true up=true scan=305" in out,out
    h=adb("logcat","-d",timeout=40).stdout.decode("utf-8","replace")
    (EV/"native-misclassified-tv-buttons.log").write_text(h)
    assert "key=256 canonical=96 originalSource=257 normalizedSource=1025 action=0 scan=304" in h,h[-2000:]
    assert "key=257 canonical=97 originalSource=257 normalizedSource=1025 action=0 scan=305" in h,h[-2000:]
    assert "key=23 canonical=108 originalSource=257 normalizedSource=1025 action=0 scan=315" in h
    assert "key=23 canonical=109 originalSource=257 normalizedSource=1025 action=0 scan=314" in h
    assert h.count("DERBI_PAD_MENU page=teams")==1 and h.count("DERBI_PAD_MENU page=main")>=2,"misclassified A/B did not navigate and return or Start/Select incorrectly confirmed"
    print("PASS delivered TV consumer-form events with known gamepad scans: A confirms, B goes back. OS interception not simulated.",flush=True)
    adb("uninstall","com.derbi.padfixture",timeout=60,check=False)
    print("DERBI NATIVE GAMEPAD VALIDATION OK",flush=True)
finally:
    try:
        pad.stdin.write("quit\n");pad.stdin.flush();pad.wait(timeout=5)
    except Exception:pad.terminate()
    stderr.close()
