#!/usr/bin/env python3
"""Capture the actual Godot boot image on disposable Android, not a mock.
Both APKs are exact signed releases; phone GL override is test-only due to
virtual Vulkan WSI, TV28 no-Vulkan profile launches ordinarily."""
import io, json, pathlib, re, subprocess, sys, time
from PIL import Image, ImageChops, ImageStat
MODE=sys.argv[1]
OUT=pathlib.Path("splash-evidence");OUT.mkdir(exist_ok=True)
PKG="com.derbi.mobile.test"
def adb(*a,check=True,t=90):
    return subprocess.run(["adb",*a],check=check,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=t).stdout
def screen():
    return Image.open(io.BytesIO(adb("exec-out","screencap","-p",t=20))).convert("RGB")
def mean(im):
    return sum(ImageStat.Stat(im).mean)/3
def brightbox(im):
    r,g,b=im.split()
    mask=ImageChops.lighter(ImageChops.lighter(r,g),b).point(lambda x:255 if x>30 else 0)
    return mask.getbbox()
def expected(im,logo,scale):
    w,h=im.size
    if scale:
        logo=logo.resize((round(logo.width*h/logo.height),h),Image.Resampling.BILINEAR)
    out=Image.new("RGB",(w,h),(0,0,0))
    out.paste(logo,((w-logo.width)//2,(h-logo.height)//2),logo)
    return out
def measure(im,logo,scale):
    w,h=im.size
    if h<900 or w/h < 1.6:return (999,None,None)
    want=expected(im,logo,scale)
    box=brightbox(want)
    if box is None:return (999,None,None)
    err=mean(ImageChops.difference(im.resize((180,100)),want.resize((180,100))))
    merr=mean(ImageChops.difference(im.crop(box).resize((100,100)),want.crop(box).resize((100,100))))
    got=brightbox(im)
    if not got:return (999,box,None)
    bboxerr=max(abs(a-b) for a,b in zip(got,box))/h
    score=err+merr
    if err<8 and merr<18 and bboxerr<.055:
        return score,box,got
    return 100+score,box,got
def launched():
    if MODE=="tv":
        return ["shell","am","start","-a","android.intent.action.MAIN","-c","android.intent.category.LEANBACK_LAUNCHER","-p",PKG]
    # Standard native Activity; software virtual Vulkan cannot present frames.
    return ["shell","am","start","-n",PKG+"/com.godot.game.GodotApp","--esa","command_line_params","--rendering-method,gl_compatibility"]
def capture(label,logo,scale):
    adb("shell","am","force-stop",PKG);adb("logcat","-c")
    proc=subprocess.Popen(["adb",*launched()],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    best=1e9; end=time.monotonic()+95
    while time.monotonic()<end:
        try: im=screen()
        except (subprocess.CalledProcessError,subprocess.TimeoutExpired,OSError):continue
        score,want,got=measure(im,logo,scale)
        if score<best:
            best=score; im.save(OUT/(label+"-best.png"))
        if score<100 and want and got:
            im.save(OUT/(label+".png"))
            w,h=im.size
            print("LIVE BOOT SPLASH",label,"screen",im.size,"expected",want,"actual",got,"error",score,flush=True)
            return (im.size,got)
    (OUT/(label+"-logcat.txt")).write_bytes(adb("logcat","-d"))
    raise AssertionError(("real boot splash not observed",label,best))
def ver(expected):
    s=adb("shell","dumpsys","package",PKG).decode("utf-8","replace")
    assert f"versionCode={expected}" in s
    uid=adb("shell","pm","list","packages","-U",PKG).decode().strip()
    stamp=re.search(r"firstInstallTime=([^\r\n]+)",s).group(1)
    return uid,stamp
if MODE=="tv":
    feats=adb("shell","pm","list","features").decode()
    (OUT/"features.txt").write_text(feats)
    assert "android.software.leanback" in feats and "android.hardware.vulkan.version" not in feats
else:
    adb("shell","wm","size","1080x2400");adb("shell","wm","density","420")
    # Disposable emulator's one-time system overlay otherwise covers the
    # splash (actual old88 screenshot showed "Viewing full screen / Got it").
    # Do not change application logic or user hardware settings.
    adb("shell","settings","put","secure","immersive_mode_confirmations","confirmed")
    assert "confirmed" in adb("shell","settings","get","secure","immersive_mode_confirmations").decode()

adb("install","DERBI-88.apk",t=240)
oldid=ver(88)
old=Image.open("native/assets/logo_cut.png").convert("RGBA")
new=Image.open("native/assets/logo_splash.png").convert("RGBA")
assert new.size==(768,900) and new.crop((24,104,744,796)).tobytes()==old.tobytes()
osz,obox=capture("old88-startup",old,False)
adb("shell","am","force-stop",PKG)
adb("install","-r","DERBI-Test.apk",t=240)
assert ver(89)==oldid,"upgrade must retain UID and first install"
nsz,nbox=capture("new89-startup",new,True)
assert osz==nsz, (osz,nsz)
w,h=nsz
assert h==1080 and (abs(w/h-(16/9 if MODE=="tv" else 20/9))<0.03),nsz
oldwidth=obox[2]-obox[0];newwidth=nbox[2]-nbox[0]
ratio=newwidth/oldwidth
assert 1.14<=ratio<=1.26,(oldwidth,newwidth,ratio)
assert nbox[0]>0 and nbox[1]>35 and nbox[2]<w and nbox[3]<h-35,nbox
print("NATIVE SAME PACKAGE UPGRADE AND REAL RESPONSIVE LOGO PASS",oldwidth,newwidth,ratio,flush=True)
# Rendered home, not splash: reference is exact current source screenshot.
ref=Image.open("home-reference/visual-"+("1920x1080" if MODE=="tv" else "2000x900")+"/clean.png").convert("RGB").resize((w,h))
end=time.monotonic()+120
while time.monotonic()<end:
    try: im=screen()
    except (subprocess.CalledProcessError,subprocess.TimeoutExpired,OSError):continue
    if im.size!=ref.size:continue
    # Static non-header controls plus upper-left (team area removed).
    errs=[]
    for frac in [(0.25,.18,.76,.50),(.25,.51,.77,.83),(.07,.12,.29,.20)]:
        box=tuple(round(v*(w if i%2==0 else h)) for i,v in enumerate(frac))
        errs.append(mean(ImageChops.difference(im.crop(box).resize((80,40)),ref.crop(box).resize((80,40)))))
    if max(errs)<9:
        im.save(OUT/"new89-home.png")
        print("NATIVE REAL HOME WITH EMPTY TEAM HEADER PASS",errs,flush=True)
        break
    time.sleep(.25)
else: raise AssertionError("actual home not rendered after splash")
logs=adb("logcat","-d").decode("utf-8","replace");(OUT/"native-launch.log").write_text(logs)
pid=adb("shell","pidof",PKG).decode().strip().split()[0]
app_logs=adb("logcat","-d","--pid="+pid).decode("utf-8","replace")
(OUT/"native-app-pid-log.txt").write_text(app_logs)
assert not re.search(r"FATAL EXCEPTION|SCRIPT ERROR|Parse Error",app_logs),app_logs[-2500:]
assert re.search(r"(?:ResumedActivity|mResumedActivity).*"+re.escape(PKG),adb("shell","dumpsys","activity","activities").decode("utf-8","replace"))
if MODE=="tv": assert "Android TV automatic gl_compatibility before Godot startup" in app_logs
(OUT/"measurements.json").write_text(json.dumps({"screen":[w,h],"old_bbox":obox,"new_bbox":nbox,"width_ratio":ratio,"mode":MODE},indent=2))
print("DERBI NATIVE SPLASH AND HOME VALIDATION OK",MODE)
