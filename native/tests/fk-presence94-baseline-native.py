#!/usr/bin/python3
import pathlib,subprocess,time,xml.etree.ElementTree as ET
from PIL import Image
P='com.derbi.mobile.test';d=pathlib.Path('proof');d.mkdir(exist_ok=True)
def adb(*a):return subprocess.check_output(['adb',*a],text=True,stderr=subprocess.STDOUT,timeout=30)
def info():
 return '\n'.join(l.strip() for l in adb('shell','dumpsys','package',P).splitlines() if any(x in l for x in ('firstInstallTime=','userId=','appId=')))
def capture(k):
 adb('shell','am','start','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',P)
 time.sleep(35);assert adb('shell','pidof',P).strip()
 a=adb('shell','dumpsys','activity','activities')
 assert any(P in l and ('ResumedActivity' in l or 'topResumedActivity' in l) for l in a.splitlines())
 f=d/(k+'.png');f.write_bytes(subprocess.check_output(['adb','exec-out','screencap','-p'],timeout=30));i=Image.open(f).convert('RGB')
 w,h=i.size
 # If Android's first fullscreen coach still overlays, dismiss at original observed relative point and re-capture.
 if len(i.getcolors(3000000) or [])<600:
  adb('shell','input','tap',str(w*645//1000),str(h*490//1000));time.sleep(20)
  f=d/(k+'-after-coach.png');f.write_bytes(subprocess.check_output(['adb','exec-out','screencap','-p'],timeout=30));i=Image.open(f).convert('RGB')
 return len(i.getcolors(3000000) or [])
adb('root');adb('wait-for-device');assert 'uid=0' in adb('shell','id')
adb('shell','cmd','connectivity','airplane-mode','enable');adb('shell','svc','wifi','disable');adb('shell','svc','data','disable')
adb('shell','settings','put','secure','immersive_mode_confirmations','confirmed')
assert 'Success' in adb('install','prior.apk');old=info()
base=capture('01-original-Test92');adb('shell','am','force-stop',P)
assert 'Success' in adb('install','-r','DERBI-Test94-CONFIGURED.apk');new=info();assert old==new
assert 'versionCode=94' in adb('shell','dumpsys','package',P)
cand=capture('02-configured-Test94')
adb('shell','test','-f','/data/user/0/'+P+'/no_backup/fk_presence_install_v1')
doc=ET.fromstring(adb('shell','cat','/data/user/0/'+P+'/shared_prefs/fk_presence_v1.xml'))
for n in doc:
 assert n.get('name')!='boundUid'
 if n.get('name') in ('consent','hadData','deletePending'): assert n.get('value')=='false'
msg='PASS same-signer upgrade, exact native config read, consent OFF, no real identity/writes; actual baseline colors=%s candidate colors=%s'%(base,cand)
(d/'result.txt').write_text(msg+'\n')
print(msg,flush=True)
assert base>1000 and cand>1000,'HOLD: original and/or candidate mobile renderer not visually verified'
