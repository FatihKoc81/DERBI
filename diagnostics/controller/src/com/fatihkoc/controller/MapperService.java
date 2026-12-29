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
    static volatile boolean learning=false, diagnostic=false, captureAll=false;
    static volatile int captureDeviceId=-1, learnedDeviceId=-1;
    static volatile long captureUntil=0;
    static volatile String captureStatus="";
    static boolean capturing(){return (learning||diagnostic)&&android.os.SystemClock.elapsedRealtime()<captureUntil;}
    static void beginCapture(boolean learn,InputDevice d,boolean all){
        last=""; captureStatus=""; learning=learn; diagnostic=!learn;captureAll=all&&!learn;
        captureDeviceId=d==null?-1:d.getId();
        captureUntil=android.os.SystemClock.elapsedRealtime()+10000;
    }
    static boolean acceptsCapture(SharedPreferences p,KeyEvent e){
        if(!capturing()||e.getAction()!=KeyEvent.ACTION_DOWN||e.getRepeatCount()!=0||!allowedDevice(e.getDevice()))return false;
        if(captureAll&&diagnostic)return true;
        InputDevice selected=GamepadIdentity.selected(p);
        return selected!=null&&selected.getId()==captureDeviceId&&e.getDeviceId()==captureDeviceId;
    }
    static void cancelCapture(String reason){
        if(learning||diagnostic)captureStatus=reason;
        learning=false;diagnostic=false;captureAll=false;captureDeviceId=-1;
    }
    static void expireCapture(){
        if((learning||diagnostic)&&!capturing())cancelCapture("10 saniyede tuş olayı alınmadı. TV bu kısayolu Android'den önce işliyor olabilir. Başka bir tuşu deneyin.");
    }
    static String describe(KeyEvent e){
        InputDevice d=e.getDevice();
        return (d==null?"":GamepadIdentity.runtimeLabel(d)+" • ")+"Kod: "+e.getScanCode()+"   Android: "+e.getKeyCode()+" ("+KeyEvent.keyCodeToString(e.getKeyCode())+") • Kaynak 0x"+Integer.toHexString(e.getSource());
    }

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
        return n.equals("bt_rc833a_b1")||n.startsWith("bt_rc833a_b1 ")||n.contains("ir receiver")||n.contains("infrared receiver")||n.contains("ir remote")||n.contains("infrared remote")||n.contains("virtual search gamepad");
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
    // Migrate only actually invalid or ambiguous legacy selections; never map a TV receiver.
    static boolean repairLegacySelection(SharedPreferences p){
        GamepadIdentity.noteAmbiguities(p);
        String id=p.getString("device","");
        if(id.isEmpty())return false;
        boolean seen=false,valid=false;
        for(int did:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(did);
            if(d!=null&&id.equals(d.getDescriptor())){seen=true;if(allowedDevice(d))valid=true;}
        }
        if(receiverName(p.getString("name",""))||(seen&&!valid)){
            p.edit().remove("device").remove("name").remove("profile").putBoolean("enabled",false).apply();
            GamepadIdentity.forgetRuntime();
            cancelCapture("TV kumandası alıcısı veya sanal arama cihazı oyun kolu değildir. Gerçek kolunuzu seçin.");
            captureStatus="TV kumandası alıcısı veya sanal arama cihazı oyun kolu değildir. Gerçek kolunuzu seçin.";
            return true;
        }
        if(p.getString("profile","").isEmpty()&&GamepadIdentity.descriptorCount(id)>1&&p.getBoolean("enabled",false)){
            p.edit().putBoolean("enabled",false).apply();
            captureStatus="Birden fazla aynı cihaz kimliği var. 2. düğmeyle doğru Android girişini seçin.";
            return true;
        }
        return false;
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
        if(!p.getBoolean("consent",false))return false;
        if(e.getAction()!=KeyEvent.ACTION_DOWN)return false;
        if(held.contains(full))return true;
        expireCapture();
        if(capturing()){
            if(!acceptsCapture(p,e))return false; // no stored action while identifying device
            last=describe(e);
            boolean assign=learning&&GamepadIdentity.profileUnique(d);
            captureStatus="Sistem filtresi tuşu gördü: "+last;
            if(learning&&!assign)captureStatus+=" • Aynı kimlik ve özellikli iki cihaz; kalıcı atama yapılmadı.";
            learning=false;diagnostic=false;captureAll=false;captureDeviceId=-1;
            if(assign){learnedId=id;learnedLabel=last;learnedDeviceId=d.getId();learnedAt=android.os.SystemClock.elapsedRealtime();}
            held.add(full);return true;
        }
        if(!p.getBoolean("enabled",false))return false;
        int action=GamepadIdentity.mappingAction(p,d,id);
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
