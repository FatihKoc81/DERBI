package com.fatihkoc.controllerdiagnostics;
import android.accessibilityservice.*;
import android.content.Intent;
import android.hardware.input.InputManager;
import android.os.*;
import android.view.*;
import android.view.accessibility.AccessibilityEvent;
import java.util.*;
/** User explicitly enables Android's standard key-filter service. No content, gestures, injection, network or ADB. */
public final class ShortcutGuardService extends AccessibilityService implements InputManager.InputDeviceListener {
 static ShortcutGuardService instance;
 static final long LEARN_MS=10000L, GUARD_MS=30*60*1000L;
 static String state="Kapalı • hiçbir tuş engellenmiyor", observed="";
 static int blocked=0;
 final Handler h=new Handler(Looper.getMainLooper());
 InputManager manager;
 InputDevice device;
 int code=-1,scan=-1,source=-1;
 long learnUntil=0,guardUntil=0;
 boolean held=false,clearAfterUp=false;
 String action="Engelle";
 final Runnable expire=()->{if(guardUntil>0&&SystemClock.elapsedRealtime()>=guardUntil)stopGuard("30 dakika doldu");};
 static boolean ready(){return instance!=null;}
 static boolean critical(int c){switch(c){
  case KeyEvent.KEYCODE_HOME:case KeyEvent.KEYCODE_BACK:case KeyEvent.KEYCODE_POWER:case KeyEvent.KEYCODE_SLEEP:case KeyEvent.KEYCODE_WAKEUP:
  case KeyEvent.KEYCODE_VOLUME_UP:case KeyEvent.KEYCODE_VOLUME_DOWN:case KeyEvent.KEYCODE_VOLUME_MUTE:case KeyEvent.KEYCODE_MUTE:
  case KeyEvent.KEYCODE_APP_SWITCH:case KeyEvent.KEYCODE_ASSIST:case KeyEvent.KEYCODE_VOICE_ASSIST:case KeyEvent.KEYCODE_SETTINGS:
  case KeyEvent.KEYCODE_CALL:case KeyEvent.KEYCODE_ENDCALL:case KeyEvent.KEYCODE_NOTIFICATION:case KeyEvent.KEYCODE_DPAD_CENTER:
  case KeyEvent.KEYCODE_DPAD_UP:case KeyEvent.KEYCODE_DPAD_DOWN:case KeyEvent.KEYCODE_DPAD_LEFT:case KeyEvent.KEYCODE_DPAD_RIGHT:
  case KeyEvent.KEYCODE_ENTER:return true;default:return false;}}
 static boolean unique(InputDevice target){if(!DiagnosticDevices.allowedDevice(target))return false;int n=0;for(InputDevice d:GamepadIdentity.connected())if(target.getDescriptor().equals(d.getDescriptor())&&target.getVendorId()==d.getVendorId()&&target.getProductId()==d.getProductId()&&target.getName().equals(d.getName()))n++;return n==1;}
 static boolean same(InputDevice a,InputDevice b){return DiagnosticDevices.allowedDevice(a)&&DiagnosticDevices.allowedDevice(b)&&a.getId()==b.getId()&&a.getDescriptor().equals(b.getDescriptor())&&a.getVendorId()==b.getVendorId()&&a.getProductId()==b.getProductId()&&a.getName().equals(b.getName());}
 boolean current(){return device!=null&&same(device,InputDevice.getDevice(device.getId()))&&unique(device);}
 void beginLearn(InputDevice d){if(!unique(d)){state="Tek ve gerçek bir oyun kolu seçin; aynı kimlikli iki cihazda filtre yok.";return;}stopGuard("Öğrenme");if(held){state="Önce önceki tuşu bırakın";return;}device=d;code=scan=source=-1;observed="";blocked=0;learnUntil=SystemClock.elapsedRealtime()+LEARN_MS;state="10 saniye içinde yalnız engellenecek fiziksel tuşa basın";}
 void cancelLearn(){if(learnUntil>0){learnUntil=0;state="Öğrenme kapandı; filtre etkin değil";}}
 void enableGuard(String choice){if(!current()||code<0||learnUntil>0||held){state="Önce tuşu öğrenin, bırakın ve cihaz bağlı kalsın";return;}if(!"Engelle".equals(choice)&&!"Ana sayfa".equals(choice)&&!"Geri".equals(choice)){state="Desteklenmeyen işlem";return;}
  action=choice;blocked=0;guardUntil=SystemClock.elapsedRealtime()+GUARD_MS;h.removeCallbacks(expire);h.postDelayed(expire,GUARD_MS);state="Etkin 30 dk • "+choice+" • yalnız öğrenilen gerçek tuş";}
 void stopGuard(String why){guardUntil=0;learnUntil=0;h.removeCallbacks(expire);state=why+" • filtre kapalı";}
 void reset(){stopGuard("Durduruldu");if(held)clearAfterUp=true;else{device=null;code=scan=source=-1;observed="";}}
 @Override protected void onServiceConnected(){super.onServiceConnected();AccessibilityServiceInfo info=getServiceInfo();if(info==null||(info.getCapabilities()&AccessibilityServiceInfo.CAPABILITY_CAN_REQUEST_FILTER_KEY_EVENTS)==0){instance=null;state="Android tuş filtresi yeteneği vermedi";return;}
  info.flags|=AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS;setServiceInfo(info);manager=(InputManager)getSystemService(INPUT_SERVICE);manager.registerInputDeviceListener(this,h);instance=this;state="Hizmet açık • filtre kapalı";}
 @Override public void onAccessibilityEvent(AccessibilityEvent e){} // never inspect UI or other applications
 @Override public void onInterrupt(){reset();}
 @Override public boolean onUnbind(Intent i){cleanup();return super.onUnbind(i);}
 @Override public void onDestroy(){cleanup();super.onDestroy();}
 void cleanup(){if(manager!=null){manager.unregisterInputDeviceListener(this);manager=null;}reset();held=false;device=null;code=scan=source=-1;if(instance==this)instance=null;state="Hizmet kapalı";}
 @Override public void onInputDeviceRemoved(int id){if(device!=null&&id==device.getId()){reset();held=false;device=null;state="Seçili cihaz ayrıldı • yeniden seçip öğrenin";}}
 @Override public void onInputDeviceAdded(int id){if(device!=null&&!unique(device))reset();}
 @Override public void onInputDeviceChanged(int id){if(device!=null&&!current())reset();}
 boolean match(KeyEvent e){return same(device,e.getDevice())&&code==e.getKeyCode()&&scan==e.getScanCode()&&source==e.getSource();}
 @Override protected boolean onKeyEvent(KeyEvent e){
  if(held&&match(e)){if(e.getAction()==KeyEvent.ACTION_UP){held=false;if(clearAfterUp){clearAfterUp=false;device=null;code=scan=source=-1;observed="";}}return true;}
  if(critical(e.getKeyCode())||!current()||!same(device,e.getDevice()))return false;
  long now=SystemClock.elapsedRealtime();
  if(learnUntil>0&&now>=learnUntil){learnUntil=0;state="Tuş olayı alınmadı • TV önce işlemiş olabilir";}
  if(guardUntil>0&&now>=guardUntil)stopGuard("30 dakika doldu");
  if(e.getAction()!=KeyEvent.ACTION_DOWN||e.getRepeatCount()!=0)return false;
  if(learnUntil>now){if(e.getScanCode()==0&&e.getKeyCode()==KeyEvent.KEYCODE_UNKNOWN)return false;code=e.getKeyCode();scan=e.getScanCode();source=e.getSource();observed=DiagnosticDevices.describe(e);learnUntil=0;held=true;state="Android filtreye teslim etti • öğrenildi, etkinleştirme bekleniyor";return true;}
  if(guardUntil>now&&match(e)){held=true;blocked++;state="Etkin • engellenen basım "+blocked+" • "+action;
   if("Ana sayfa".equals(action))performGlobalAction(GLOBAL_ACTION_HOME);else if("Geri".equals(action))performGlobalAction(GLOBAL_ACTION_BACK);
   return true;}
  return false;
 }
 void tick(){long now=SystemClock.elapsedRealtime();if(learnUntil>0&&now>=learnUntil){learnUntil=0;state="Tuş olayı alınmadı • TV önce işlemiş olabilir";}if(guardUntil>0&&now>=guardUntil)stopGuard("30 dakika doldu");}
}
