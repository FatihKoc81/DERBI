package com.fatihkoc.controller;
import android.accessibilityservice.AccessibilityService;
import android.accessibilityservice.AccessibilityServiceInfo;
import android.content.SharedPreferences;
import android.os.Build;
import android.view.*;
import android.view.accessibility.*;
import java.util.*;

public class MapperService extends AccessibilityService {
    static volatile MapperService instance;
    static boolean isReady(){return instance!=null;}
    static volatile boolean learning=false, diagnostic=false;
    static volatile long captureUntil=0;
    static volatile String captureStatus="";
    static boolean capturing(){return (learning||diagnostic)&&android.os.SystemClock.elapsedRealtime()<captureUntil;}
    static void beginCapture(boolean learn){
        last=""; captureStatus=""; learning=learn; diagnostic=!learn;
        captureUntil=android.os.SystemClock.elapsedRealtime()+10000;
    }
    static void cancelCapture(String reason){
        if(learning||diagnostic)captureStatus=reason;
        learning=false;diagnostic=false;
    }
    static void expireCapture(){
        if((learning||diagnostic)&&!capturing())cancelCapture("10 saniyede tuş olayı alınmadı. TV bu kısayolu Android'den önce işliyor olabilir. Başka bir tuşu deneyin.");
    }
    static String describe(KeyEvent e){return "Kod: "+e.getScanCode()+"   Android: "+e.getKeyCode()+" ("+KeyEvent.keyCodeToString(e.getKeyCode())+")";}

    static volatile String last="", learnedId="", learnedLabel="";
    static volatile long learnedAt=0;
    static final String[] ACTIONS={"Normal bırak","Engelle","Geri","Ana sayfa","Tamam","Son uygulamalar","Bildirimler","Ses artır","Ses azalt","Yukarı (Android 13+)","Aşağı (Android 13+)","Sol (Android 13+)","Sağ (Android 13+)"};
    final HashSet<String> held=new HashSet<>();
    SharedPreferences p;
    public static String key(KeyEvent e){ return e.getScanCode()!=0?"S"+e.getScanCode():"K"+e.getKeyCode(); }
    static String descriptor(InputDevice d){return d==null?"":d.getDescriptor();}
    static String row(String d,String key){return "map:"+d+":"+key;}
    static boolean receiverName(String raw){
        String n=raw==null?"":raw.toLowerCase(java.util.Locale.ROOT);
        return n.contains("ir receiver")||n.contains("infrared receiver")||n.contains("ir remote")||n.contains("infrared remote");
    }
    static boolean physical(InputDevice d){return d!=null&&!d.isVirtual()&&d.getId()>=0;}
    // Real controller capability, not merely a physical Android input device.
    // An IR TV receiver, ordinary keyboard or D-pad-only remote is not safe to remap.
    static boolean allowedDevice(InputDevice d){
        if(!physical(d)||receiverName(d.getName()))return false;
        if(d.supportsSource(InputDevice.SOURCE_GAMEPAD)||d.supportsSource(InputDevice.SOURCE_JOYSTICK))return true;
        try {
            boolean[] gameKeys=d.hasKeys(KeyEvent.KEYCODE_BUTTON_A,KeyEvent.KEYCODE_BUTTON_B,KeyEvent.KEYCODE_BUTTON_X,KeyEvent.KEYCODE_BUTTON_Y,
                KeyEvent.KEYCODE_BUTTON_L1,KeyEvent.KEYCODE_BUTTON_R1,KeyEvent.KEYCODE_BUTTON_START,KeyEvent.KEYCODE_BUTTON_SELECT);
            int n=0;for(boolean yes:gameKeys)if(yes)n++;
            return n>=2;
        }catch(RuntimeException ignored){return false;}
    }
    static String capabilities(InputDevice d){
        if(d.supportsSource(InputDevice.SOURCE_GAMEPAD)&&d.supportsSource(InputDevice.SOURCE_JOYSTICK))return "Gamepad + joystick";
        if(d.supportsSource(InputDevice.SOURCE_GAMEPAD))return "Gamepad";
        if(d.supportsSource(InputDevice.SOURCE_JOYSTICK))return "Joystick";
        return "Oyun tuşları";
    }
    static InputDevice findDevice(String descriptor){
        if(descriptor==null||descriptor.isEmpty())return null;
        for(int id:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(id);
            if(d!=null&&descriptor.equals(d.getDescriptor()))return d;
        }
        return null;
    }
    // 1.0.0 could persist a TV IR receiver. Reset only that invalid selection.
    // Valid saved gamepad assignments, consent and disconnected-device choices stay intact.
    static boolean repairLegacySelection(SharedPreferences p){
        String id=p.getString("device","");
        if(id.isEmpty())return false;
        InputDevice d=findDevice(id);
        if(!receiverName(p.getString("name",""))&&(d==null||allowedDevice(d)))return false;
        p.edit().remove("device").remove("name").putBoolean("enabled",false).apply();
        cancelCapture("TV kumandası alıcısı oyun kolu değildir. 2. düğmeyle gerçek oyun kolunuzu seçin.");
        captureStatus="TV kumandası alıcısı oyun kolu değildir. 2. düğmeyle gerçek oyun kolunuzu seçin.";
        return true;
    }
    @Override public void onServiceConnected(){
        super.onServiceConnected();
        p=getSharedPreferences("map",MODE_PRIVATE);
        repairLegacySelection(p);
        AccessibilityServiceInfo info=getServiceInfo();
        if(info!=null&&(info.getCapabilities()&AccessibilityServiceInfo.CAPABILITY_CAN_REQUEST_FILTER_KEY_EVENTS)!=0){
            if((info.flags&AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS)==0){
                info.flags|=AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS;
                setServiceInfo(info);
            }
            instance=this;
            android.util.Log.i("Controller","Accessibility service connected; key filter requested");
        }else{
            if(instance==this)instance=null;
            android.util.Log.w("Controller","Accessibility service connected without key filter capability");
        }
    }
    @Override public boolean onUnbind(android.content.Intent i){if(instance==this)instance=null;cancelCapture("Hizmet bağlantısı kesildi.");held.clear();return super.onUnbind(i);}
    @Override public void onDestroy(){if(instance==this)instance=null;cancelCapture("Hizmet bağlantısı kesildi.");held.clear();super.onDestroy();}
    @Override public void onAccessibilityEvent(AccessibilityEvent e){}
    @Override public void onInterrupt(){held.clear();}
    @Override protected boolean onKeyEvent(KeyEvent e) {
        InputDevice d=e.getDevice();
        if(p==null)return false;
        String id=key(e), full=e.getDeviceId()+":"+id;
        // An already-consumed down must always consume its matching up.
        if(e.getAction()==KeyEvent.ACTION_UP&&held.remove(full))return true;
        if(!allowedDevice(d))return false;
        String desc=descriptor(d);
        if(!p.getBoolean("consent",false))return false;
        String selected=p.getString("device","");
        if(e.getAction()!=KeyEvent.ACTION_DOWN)return false;
        if(held.contains(full))return true;
        expireCapture();
        if(capturing()&&selected.equals(desc)&&e.getRepeatCount()==0){
            last=describe(e);
            boolean assign=learning;
            captureStatus="Sistem filtresi tuşu gördü: "+last;
            learning=false;diagnostic=false;
            if(assign){learnedId=id;learnedLabel=last;learnedAt=android.os.SystemClock.elapsedRealtime();}
            held.add(full);return true;
        }
        if(!p.getBoolean("enabled",false))return false;
        int action=p.getInt(row(desc,id),0);
        if(action<=0||action>=ACTIONS.length)return false;
        held.add(full);
        if(e.getRepeatCount()==0)doAction(action);
        return true;
    }
    private void doAction(int a){
        switch(a){
            case 1: break;
            case 2: performGlobalAction(GLOBAL_ACTION_BACK);break;
            case 3: performGlobalAction(GLOBAL_ACTION_HOME);break;
            case 4: if(Build.VERSION.SDK_INT>=33&&performGlobalAction(GLOBAL_ACTION_DPAD_CENTER))break; clickFocus();break;
            case 5: performGlobalAction(GLOBAL_ACTION_RECENTS);break;
            case 6: performGlobalAction(GLOBAL_ACTION_NOTIFICATIONS);break;
            case 7: case 8:
                android.media.AudioManager am=(android.media.AudioManager)getSystemService(AUDIO_SERVICE);
                if(am!=null)am.adjustStreamVolume(android.media.AudioManager.STREAM_MUSIC,a==7?android.media.AudioManager.ADJUST_RAISE:android.media.AudioManager.ADJUST_LOWER,android.media.AudioManager.FLAG_SHOW_UI);break;
            case 9: case 10:case 11:case 12:
                if(Build.VERSION.SDK_INT>=33)performGlobalAction(new int[]{GLOBAL_ACTION_DPAD_UP,GLOBAL_ACTION_DPAD_DOWN,GLOBAL_ACTION_DPAD_LEFT,GLOBAL_ACTION_DPAD_RIGHT}[a-9]);
                break;
        }
    }
    private void clickFocus(){
        AccessibilityNodeInfo root=getRootInActiveWindow();
        if(root==null)return;
        AccessibilityNodeInfo n=root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
        if(n==null)n=root.findFocus(AccessibilityNodeInfo.FOCUS_ACCESSIBILITY);
        if(n!=null){
            for(int i=0;i<5&&n!=null;i++){
                if(n.isEnabled()&&n.isClickable()&&n.performAction(AccessibilityNodeInfo.ACTION_CLICK))break;
                AccessibilityNodeInfo old=n;n=n.getParent();old.recycle();
            }
            if(n!=null)n.recycle();
        }
        root.recycle();
    }
}
