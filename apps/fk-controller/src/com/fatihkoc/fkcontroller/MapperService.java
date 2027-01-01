package com.fatihkoc.fkcontroller;
import android.accessibilityservice.AccessibilityService;
import android.accessibilityservice.AccessibilityServiceInfo;
import android.content.SharedPreferences;
import android.os.Build;
import android.view.*;
import android.view.accessibility.*;
import java.util.*;

public class MapperService extends AccessibilityService {
    static volatile MapperService instance;
    // 1.0.1 main screen: while it is in front, gamepad keys are taken here in the system
    // filter (before the TV's own shortcut handling) and only shown on the big gamepad.
    interface KeyTap{void onFilterKey(KeyEvent e);}
    static volatile KeyTap tap;
    static final android.os.Handler MAIN=new android.os.Handler(android.os.Looper.getMainLooper());
    // 1.0.1 shortcut lock: keys from a real gamepad that are not ordinary gamepad/navigation
    // keys (YouTube/Netflix/browser/music/search style app keys) never reach the TV.
    static volatile String lockStatus="";
    static volatile int lockCount=0;
    static boolean passKey(int k){
        if(KeyEvent.isGamepadButton(k))return true;
        if(k>=KeyEvent.KEYCODE_0&&k<=KeyEvent.KEYCODE_9)return true;
        if(k>=KeyEvent.KEYCODE_A&&k<=KeyEvent.KEYCODE_Z)return true;
        switch(k){
            case KeyEvent.KEYCODE_DPAD_UP:case KeyEvent.KEYCODE_DPAD_DOWN:case KeyEvent.KEYCODE_DPAD_LEFT:case KeyEvent.KEYCODE_DPAD_RIGHT:case KeyEvent.KEYCODE_DPAD_CENTER:
            case KeyEvent.KEYCODE_DPAD_UP_LEFT:case KeyEvent.KEYCODE_DPAD_UP_RIGHT:case KeyEvent.KEYCODE_DPAD_DOWN_LEFT:case KeyEvent.KEYCODE_DPAD_DOWN_RIGHT:
            case KeyEvent.KEYCODE_ENTER:case KeyEvent.KEYCODE_NUMPAD_ENTER:case KeyEvent.KEYCODE_BACK:case KeyEvent.KEYCODE_ESCAPE:
            case KeyEvent.KEYCODE_SPACE:case KeyEvent.KEYCODE_TAB:case KeyEvent.KEYCODE_DEL:
            case KeyEvent.KEYCODE_SHIFT_LEFT:case KeyEvent.KEYCODE_SHIFT_RIGHT:case KeyEvent.KEYCODE_CTRL_LEFT:case KeyEvent.KEYCODE_CTRL_RIGHT:case KeyEvent.KEYCODE_ALT_LEFT:case KeyEvent.KEYCODE_ALT_RIGHT:
            case KeyEvent.KEYCODE_HOME:case KeyEvent.KEYCODE_POWER:case KeyEvent.KEYCODE_SLEEP:case KeyEvent.KEYCODE_WAKEUP:
            case KeyEvent.KEYCODE_VOLUME_UP:case KeyEvent.KEYCODE_VOLUME_DOWN:case KeyEvent.KEYCODE_VOLUME_MUTE:
                return true;
        }
        return false;
    }
    static boolean shortcutKey(int k){return !passKey(k);}
    static boolean isReady(){return instance!=null;}
    static volatile boolean learning=false, diagnostic=false, captureAll=false;
    static volatile int captureDeviceId=-1, learnedDeviceId=-1;
    static volatile long captureUntil=0;
    static volatile String captureStatus="";
    // 1.0.6 easy setup: the next learned key is saved directly with this action (0 = ask with dialog).
    static volatile int wizardAction=0;
    static volatile long wizardSavedAt=0;
    static volatile String wizardSavedLabel="";
    // 1.0.6 TV profile: mappings pause while a game is in front, so the game gets the real buttons.
    static volatile String foregroundPackage="";
    static volatile boolean foregroundGame=false;
    // Separate nonpersistent, opt-in shortcut guard; ordinary stored mappings remain untouched.
    static volatile long guardLearnUntil=0,guardUntil=0;
    static volatile InputDevice guardDevice;
    static volatile String guardSignature="";
    static volatile String guardStatus="";
    static String guardKey(KeyEvent e){return e.getKeyCode()+":"+e.getScanCode()+":"+e.getSource();}
    static void stopGuard(){guardLearnUntil=0;guardUntil=0;guardDevice=null;guardSignature="";guardStatus="Kısayol engeli kapalı.";}
    static void learnGuard(InputDevice d){stopGuard();guardDevice=d;guardLearnUntil=android.os.SystemClock.elapsedRealtime()+10000;guardStatus="10 saniye içinde yalnız engellenecek fiziksel tuşa basın.";}
    static boolean guardReady(SharedPreferences prefs){
        InputDevice d=guardDevice;
        if(d==null)return false;
        InputDevice now=InputDevice.getDevice(d.getId()), selected=GamepadIdentity.selected(prefs);
        return allowedDevice(now)&&GamepadIdentity.sameRuntime(d,now)&&GamepadIdentity.sameRuntime(d,selected)&&GamepadIdentity.profileUnique(now)&&prefs.getBoolean("consent",false);
    }
    static boolean enableGuard(SharedPreferences prefs){
        if(!guardReady(prefs)||guardSignature.isEmpty())return false;
        guardUntil=android.os.SystemClock.elapsedRealtime()+30*60*1000L;guardLearnUntil=0;guardStatus="Seçili tuş 30 dakika engellenecek. Oyuna da iletilmez.";return true;
    }
    static void expireGuard(SharedPreferences prefs){
        long now=android.os.SystemClock.elapsedRealtime();
        if(guardDevice!=null&&!guardReady(prefs)){stopGuard();return;}
        if(guardLearnUntil>0&&now>=guardLearnUntil){stopGuard();guardStatus="Android filtresine tuş ulaşmadı; engel kurulmadı. TV/kol kısayolu önce işlenmiş olabilir.";}
        if(guardUntil>0&&now>=guardUntil)stopGuard();
    }
    static boolean unsafeGuard(int k){return k==KeyEvent.KEYCODE_POWER||k==KeyEvent.KEYCODE_SLEEP||k==KeyEvent.KEYCODE_WAKEUP||k==KeyEvent.KEYCODE_VOLUME_UP||k==KeyEvent.KEYCODE_VOLUME_DOWN||k==KeyEvent.KEYCODE_VOLUME_MUTE||k==KeyEvent.KEYCODE_HOME||k==KeyEvent.KEYCODE_BACK||k==KeyEvent.KEYCODE_ASSIST||k==KeyEvent.KEYCODE_VOICE_ASSIST;}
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
        wizardAction=0;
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
    final HashSet<String> guardHeld=new HashSet<>();
    SharedPreferences p;
    android.hardware.input.InputManager inputManager;
    final android.hardware.input.InputManager.InputDeviceListener guardListener=new android.hardware.input.InputManager.InputDeviceListener(){public void onInputDeviceAdded(int id){} public void onInputDeviceRemoved(int id){if(guardDevice!=null&&guardDevice.getId()==id)stopGuard();} public void onInputDeviceChanged(int id){if(guardDevice!=null&&guardDevice.getId()==id)stopGuard();}};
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
        inputManager=(android.hardware.input.InputManager)getSystemService(INPUT_SERVICE);if(inputManager!=null){inputManager.unregisterInputDeviceListener(guardListener);inputManager.registerInputDeviceListener(guardListener,new android.os.Handler(getMainLooper()));}
        AccessibilityServiceInfo info=getServiceInfo();
        if(info!=null&&(info.getCapabilities()&AccessibilityServiceInfo.CAPABILITY_CAN_REQUEST_FILTER_KEY_EVENTS)!=0){
            if((info.flags&AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS)==0){
                info.flags|=AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS;
                setServiceInfo(info);
            }
            instance=this;
            p.edit().putLong("svc_connected_at",System.currentTimeMillis()).apply();
            android.util.Log.i("Controller","Accessibility service connected; key filter requested");
        }else{
            if(instance==this)instance=null;
            android.util.Log.w("Controller","Accessibility service connected without key filter capability");
        }
    }
    @Override public boolean onUnbind(android.content.Intent i){if(instance==this)instance=null;if(p!=null)p.edit().putLong("svc_lost_at",System.currentTimeMillis()).apply();cancelCapture("Hizmet bağlantısı kesildi.");stopGuard();held.clear();guardHeld.clear();return super.onUnbind(i);}
    @Override public void onDestroy(){if(inputManager!=null)inputManager.unregisterInputDeviceListener(guardListener);if(instance==this)instance=null;cancelCapture("Hizmet bağlantısı kesildi.");stopGuard();held.clear();guardHeld.clear();super.onDestroy();}
    @Override public void onAccessibilityEvent(AccessibilityEvent e){
        if(e==null||e.getEventType()!=AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED||e.getPackageName()==null)return;
        String pkg=e.getPackageName().toString();
        if(pkg.equals(foregroundPackage))return;
        // System UI and our own screen never change the game decision of the app underneath.
        if(pkg.equals("com.android.systemui"))return;
        foregroundPackage=pkg;foregroundGame=isGame(pkg);
    }
    boolean isGame(String pkg){
        if(pkg.equals(getPackageName()))return false;
        try{
            android.content.pm.ApplicationInfo a=getPackageManager().getApplicationInfo(pkg,0);
            if(Build.VERSION.SDK_INT>=26&&a.category==android.content.pm.ApplicationInfo.CATEGORY_GAME)return true;
            return (a.flags&android.content.pm.ApplicationInfo.FLAG_IS_GAME)!=0;
        }catch(Exception ignored){return false;}
    }
    static boolean pausedForGame(SharedPreferences p){return foregroundGame&&p.getBoolean("game_pause",true);}

    @Override public void onInterrupt(){held.clear();guardHeld.clear();stopGuard();}
    @Override protected boolean onKeyEvent(KeyEvent e) {
        InputDevice d=e.getDevice();
        if(p==null)return false;
        String id=key(e), full=e.getDeviceId()+":"+id;
        String exact=e.getDeviceId()+":"+guardKey(e);
        if(e.getAction()==KeyEvent.ACTION_UP&&guardHeld.remove(exact))return true;
        if(guardHeld.contains(exact))return true;
        expireGuard(p);
        if(guardDevice!=null&&d!=null&&GamepadIdentity.sameRuntime(guardDevice,d)&&e.getAction()==KeyEvent.ACTION_DOWN&&!unsafeGuard(e.getKeyCode())){
            if(guardLearnUntil>0&&e.getRepeatCount()==0){
                guardSignature=guardKey(e);guardLearnUntil=0;guardStatus="Filtre yakaladı: "+describe(e)+". Engeli başlatmak için onay verin.";guardHeld.add(exact);return true;
            }
            if(guardUntil>0&&guardSignature.equals(guardKey(e))){guardHeld.add(exact);guardStatus="Seçili tuş engellendi; 30 dakika sınırı geçerlidir.";return true;}
        }
        // An already-consumed down must always consume its matching up.
        if(e.getAction()==KeyEvent.ACTION_UP&&held.remove(full))return true;
        if(!allowedDevice(d))return false;
        if(!p.getBoolean("consent",false))return false;
        KeyTap t=tap;
        if(t!=null&&!capturing()){
            final KeyEvent copy=new KeyEvent(e);
            MAIN.post(()->{KeyTap now=tap;if(now!=null)now.onFilterKey(copy);});
            if(!unsafeGuard(e.getKeyCode()))return true;
        }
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
            if(assign&&wizardAction>0&&wizardAction<ACTIONS.length){
                p.edit().putInt(GamepadIdentity.mapPrefix(d)+id,wizardAction).apply();
                wizardSavedLabel=last;wizardSavedAt=android.os.SystemClock.elapsedRealtime();
                captureStatus="Kaydedildi: "+last+" → "+ACTIONS[wizardAction];
            }else if(assign){learnedId=id;learnedLabel=last;learnedDeviceId=d.getId();learnedAt=android.os.SystemClock.elapsedRealtime();}
            wizardAction=0;
            held.add(full);return true;
        }
        if(p.getBoolean("shortcut_lock",true)&&shortcutKey(e.getKeyCode())){
            held.add(full);lockCount++;
            lockStatus="Son engellenen kısayol: "+KeyEvent.keyCodeToString(e.getKeyCode()).replace("KEYCODE_","")+" (tarama "+e.getScanCode()+")";
            return true;
        }
        if(!p.getBoolean("enabled",false))return false;
        int action=GamepadIdentity.mappingAction(p,d,id);
        if(action<=0||action>=ACTIONS.length)return false;
        // "Engelle" holds everywhere, games included; other tasks pause while a game is in front.
        if(action!=1&&pausedForGame(p))return false;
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
