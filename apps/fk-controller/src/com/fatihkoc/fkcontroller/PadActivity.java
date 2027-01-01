package com.fatihkoc.fkcontroller;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.*;
import android.content.res.Configuration;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
import java.util.*;

/** 1.0.1 main screen: a big gamepad (TV landscape first). The pressed button lights up;
 * a wrong light can be corrected and any button can get a task right here.
 * With the accessibility service on, keys are taken in Android's filter before the TV's
 * own shortcut handling; the gamepad itself does not operate this screen. */
public final class PadActivity extends Activity implements MapperService.KeyTap {
    static final int TEAL=0xff37ead2,WHITE=0xffedf4f6,BG=0xff10171e,YELLOW=0xffffd54f,ORANGE=0xffe0aa69;
    static final int[] CODES={KeyEvent.KEYCODE_BUTTON_A,KeyEvent.KEYCODE_BUTTON_B,KeyEvent.KEYCODE_BUTTON_X,KeyEvent.KEYCODE_BUTTON_Y,
        KeyEvent.KEYCODE_BUTTON_L1,KeyEvent.KEYCODE_BUTTON_R1,KeyEvent.KEYCODE_BUTTON_L2,KeyEvent.KEYCODE_BUTTON_R2,
        KeyEvent.KEYCODE_BUTTON_THUMBL,KeyEvent.KEYCODE_BUTTON_THUMBR,KeyEvent.KEYCODE_BUTTON_SELECT,KeyEvent.KEYCODE_BUTTON_START,KeyEvent.KEYCODE_BUTTON_MODE,
        KeyEvent.KEYCODE_DPAD_UP,KeyEvent.KEYCODE_DPAD_DOWN,KeyEvent.KEYCODE_DPAD_LEFT,KeyEvent.KEYCODE_DPAD_RIGHT};
    static final String[] NAMES={"A tuşu","B tuşu","X tuşu","Y tuşu","L1 tuşu","R1 tuşu","L2 tuşu","R2 tuşu","Sol çubuk basma (L3)","Sağ çubuk basma (R3)",
        "SELECT tuşu","START tuşu","MODE / orta tuş","Yön yukarı","Yön aşağı","Yön sol","Yön sağ"};
    SharedPreferences p; GamepadVisual visual; TextView state,hint,lastKey,lockInfo; Button fix,assign,lock,access;
    InputDevice lastDevice; String lastId=""; int lastRaw=0,lastScan=0;
    final HashMap<String,Integer> downLogical=new HashMap<>();
    final Handler h=new Handler(Looper.getMainLooper());

    TextView label(String s,int size,int color){TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);t.setPadding(10,6,10,6);return t;}
    Button button(String s,Runnable r){Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setTextSize(16);b.setFocusable(true);b.setOnClickListener(v->r.run());return b;}

    @Override public void onCreate(Bundle b){super.onCreate(b);p=getSharedPreferences("map",MODE_PRIVATE);MapperService.repairLegacySelection(p);build();}
    void build(){
        boolean wide=getResources().getConfiguration().orientation!=Configuration.ORIENTATION_PORTRAIT;
        LinearLayout root=new LinearLayout(this);root.setOrientation(wide?LinearLayout.HORIZONTAL:LinearLayout.VERTICAL);root.setBackgroundColor(BG);root.setPadding(16,10,16,10);
        LinearLayout left=new LinearLayout(this);left.setOrientation(LinearLayout.VERTICAL);
        left.addView(label("FK Controller",wide?26:24,TEAL));
        hint=label("Koldaki bir tuşa basın: ekrandaki aynı tuş yanar.",17,WHITE);left.addView(hint);
        visual=new GamepadVisual(this);left.addView(visual,new LinearLayout.LayoutParams(-1,0,1));
        lastKey=label("Son tuş: henüz yok",20,YELLOW);left.addView(lastKey);
        LinearLayout side=new LinearLayout(this);side.setOrientation(LinearLayout.VERTICAL);side.setPadding(8,4,8,4);
        state=label("",16,TEAL);side.addView(state);
        fix=button("Yanlış tuş mu yandı? Düzelt",this::fixDialog);side.addView(fix);
        assign=button("Bu tuşa görev ver",this::assignDialog);side.addView(assign);
        lock=button("",()->{boolean v=!p.getBoolean("shortcut_lock",true);p.edit().putBoolean("shortcut_lock",v).apply();updateLock();msg(v?"Kısayol kilidi açık: koldan uygulama açılmaz.":"Kısayol kilidi kapalı.");});side.addView(lock);
        lockInfo=label("",14,ORANGE);side.addView(lockInfo);
        access=button("Tuşları TV'den önce yakala: erişilebilirliği aç",()->startActivity(new Intent(this,MainActivity.class).putExtra("ask_consent",true)));side.addView(access);
        side.addView(button("Diğer ayarlar ve testler",()->startActivity(new Intent(this,MainActivity.class))));
        side.addView(label("Menüleri TV kumandasıyla veya dokunarak kullanın. Bu ekranda kol tuşları yalnız gösterilir.",13,0xffb8c7d2));
        ScrollView sideScroll=new ScrollView(this);sideScroll.addView(side);
        if(wide){root.addView(left,new LinearLayout.LayoutParams(0,-1,2.2f));root.addView(sideScroll,new LinearLayout.LayoutParams(0,-1,1));}
        else{root.addView(left,new LinearLayout.LayoutParams(-1,0,1.3f));root.addView(sideScroll,new LinearLayout.LayoutParams(-1,0,1));}
        setContentView(root);
        fix.setEnabled(false);assign.setEnabled(false);updateLock();tick.run();
    }
    final Runnable tick=new Runnable(){public void run(){
        boolean up=MapperService.isReady(),consent=p.getBoolean("consent",false);
        String s=up&&consent?"● Tuşlar TV'den önce yakalanıyor":"○ Erişilebilirlik kapalı";
        if(!s.contentEquals(state.getText()))state.setText(s);
        String hs=up&&consent?"Koldaki bir tuşa basın: ekrandaki aynı tuş yanar.":"Koldaki bir tuşa basın: ekrandaki aynı tuş yanar. Erişilebilirlik kapalıyken TV'nin önce yakaladığı tuşlar burada görünmez ve engellenemez.";
        if(!hs.contentEquals(hint.getText()))hint.setText(hs);
        int vis=up&&consent?View.GONE:View.VISIBLE;if(access.getVisibility()!=vis)access.setVisibility(vis);
        updateLockInfo();
        h.postDelayed(this,500);
    }};
    void updateLock(){lock.setText("Kısayol kilidi: "+(p.getBoolean("shortcut_lock",true)?"AÇIK":"KAPALI"));updateLockInfo();}
    void updateLockInfo(){
        String s=p.getBoolean("shortcut_lock",true)
            ?"Koldan gelen uygulama açma tuşları (YouTube, Netflix, tarayıcı, müzik, arama) engellenir."+(MapperService.lockStatus.isEmpty()?"":" "+MapperService.lockStatus)
            :"Kilit kapalı: koldan gelen kısayol tuşları TV'ye geçer.";
        if(!s.contentEquals(lockInfo.getText()))lockInfo.setText(s);
    }
    @Override protected void onResume(){super.onResume();MapperService.cancelCapture("Ana ekran açıldı.");MapperService.tap=this;h.removeCallbacks(tick);h.post(tick);}
    @Override protected void onPause(){if(MapperService.tap==this)MapperService.tap=null;h.removeCallbacks(tick);downLogical.clear();visual.pressed.clear();visual.update();super.onPause();}
    @Override protected void onDestroy(){if(MapperService.tap==this)MapperService.tap=null;super.onDestroy();}

    @Override public void onFilterKey(KeyEvent e){if(!isFinishing())handle(e);}
    void handle(KeyEvent e){
        InputDevice d=e.getDevice();
        if(!MapperService.allowedDevice(d))return;
        String id=MapperService.key(e),dk=d.getId()+":"+id;
        if(e.getAction()==KeyEvent.ACTION_DOWN){
            int logical=GamepadIdentity.logical(p,d,id,e.getKeyCode());
            downLogical.put(dk,logical);visual.press(d,logical,true);
            if(e.getRepeatCount()==0){lastDevice=d;lastId=id;lastRaw=e.getKeyCode();lastScan=e.getScanCode();showLast();}
        }else if(e.getAction()==KeyEvent.ACTION_UP){
            Integer l=downLogical.remove(dk);
            visual.press(d,l==null?GamepadIdentity.logical(p,d,id,e.getKeyCode()):l,false);
        }
    }
    String nameOf(int code){for(int i=0;i<CODES.length;i++)if(CODES[i]==code)return NAMES[i];return "Diğer kod";}
    void showLast(){
        if(lastDevice==null)return;
        int logical=GamepadIdentity.logical(p,lastDevice,lastId,lastRaw);
        String task="";
        if(GamepadIdentity.profileUnique(lastDevice)){int a=GamepadIdentity.mappingAction(p,lastDevice,lastId);task="  •  Görev: "+(a>0&&a<MapperService.ACTIONS.length?MapperService.ACTIONS[a]:"Normal");}
        String locked=p.getBoolean("shortcut_lock",true)&&MapperService.shortcutKey(lastRaw)?"  •  Kilit bu tuşu engeller":"";
        lastKey.setText("Son tuş: "+nameOf(logical).replace(" tuşu","")+(GamepadIdentity.corrected(p,lastDevice,lastId)?" (düzeltildi)":"")
            +"  •  Kolun gönderdiği: "+KeyEvent.keyCodeToString(lastRaw).replace("KEYCODE_","")+" (tarama "+lastScan+")"+task+locked);
        fix.setEnabled(true);assign.setEnabled(true);
    }
    void fixDialog(){
        final InputDevice d=lastDevice;final String id=lastId;
        if(d==null){msg("Önce koldaki tuşa basın.");return;}
        ArrayList<String> items=new ArrayList<>(Arrays.asList(NAMES));items.add("Düzeltmeyi kaldır");
        new AlertDialog.Builder(this).setTitle("Bastığınız tuş hangisi?").setItems(items.toArray(new String[0]),(dlg,w)->{
            if(w>=CODES.length){p.edit().remove(GamepadIdentity.labelKey(d,id)).apply();msg("Düzeltme kaldırıldı.");}
            else{p.edit().putInt(GamepadIdentity.labelKey(d,id),CODES[w]).apply();msg("Ekranda artık "+NAMES[w]+" yanar. Oyunlar kolun kendi kodunu almaya devam eder.");}
            showLast();
        }).setNegativeButton("Vazgeç",null).show();
    }
    void assignDialog(){
        final InputDevice d=lastDevice;final String id=lastId;
        if(d==null){msg("Önce koldaki tuşa basın.");return;}
        if(!p.getBoolean("consent",false)||!MapperService.isReady()){msg("Görev için önce erişilebilirliği açın.");startActivity(new Intent(this,MainActivity.class).putExtra("ask_consent",true));return;}
        InputDevice live=InputDevice.getDevice(d.getId());
        if(!GamepadIdentity.sameRuntime(d,live)||!GamepadIdentity.profileUnique(live)){msg("Kol ayırt edilemiyor. Diğer ayarlardan kolu seçin.");return;}
        if(!GamepadIdentity.sameRuntime(GamepadIdentity.selected(p),live))GamepadIdentity.select(p,live);
        int from=GamepadIdentity.mappingAction(p,live,id);
        ArrayList<String> a=new ArrayList<>(Arrays.asList(MapperService.ACTIONS));if(Build.VERSION.SDK_INT<33)a.subList(9,a.size()).clear();
        String name=nameOf(GamepadIdentity.logical(p,live,id,lastRaw)).replace(" tuşu","");
        new AlertDialog.Builder(this).setTitle(name+" tuşuna görev seçin").setSingleChoiceItems(a.toArray(new String[0]),Math.min(from,a.size()-1),(dlg,w)->{
            p.edit().putInt(GamepadIdentity.mapPrefix(live)+id,w).putBoolean("enabled",true).apply();dlg.dismiss();showLast();
            msg(name+" → "+MapperService.ACTIONS[w]+". Bu ekrandan çıkınca çalışır.");
        }).setNegativeButton("Vazgeç",null).show();
    }
    void msg(String s){Toast.makeText(this,s,Toast.LENGTH_LONG).show();}
    // Without the service, show what Android gives this screen; the gamepad never operates it.
    @Override public boolean dispatchKeyEvent(KeyEvent e){
        InputDevice d=e.getDevice();
        if(MapperService.allowedDevice(d)&&e.getKeyCode()!=KeyEvent.KEYCODE_HOME){handle(e);return true;}
        return super.dispatchKeyEvent(e);
    }
    @Override public boolean dispatchGenericMotionEvent(MotionEvent e){
        InputDevice d=e.getDevice();
        if(MapperService.allowedDevice(d)&&(e.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK&&e.getAction()==MotionEvent.ACTION_MOVE){visual.motion(e);return true;}
        return super.dispatchGenericMotionEvent(e);
    }
}
