package com.fatihkoc.gamepadcheck;

import android.app.Activity;
import android.os.Bundle;
import android.hardware.input.InputManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.ScrollView;
import java.util.ArrayDeque;
import java.util.Locale;

/** Foreground-only local diagnostic. No internet, accessibility permissions,
 * background interception, system remapping, raw keyboard text, or unique IDs. */
public final class MainActivity extends Activity implements InputManager.InputDeviceListener {
    private TextView devices, last, historyView, analog, focus;
    private final ArrayDeque<String> history = new ArrayDeque<>();
    private int count;
    private String lastKey = "Henüz tuşa basılmadı.", lastLoss = "Henüz odak kaybı olmadı.";
    private SharedPreferences p;
    private InputManager manager;
    private boolean started;
    private long lastAxisTime;
    private static final int GAMEPAD=InputDevice.SOURCE_GAMEPAD, JOYSTICK=InputDevice.SOURCE_JOYSTICK;

    private boolean source(int s,int k){return (s&k)==k;}
    private String sourceText(int s) {
        StringBuilder b=new StringBuilder(String.format(Locale.US,"0x%08x",s));
        if(source(s,GAMEPAD)) b.append(" KOL");
        if(source(s,JOYSTICK)) b.append(" ANALOG");
        if(source(s,InputDevice.SOURCE_DPAD)) b.append(" DPAD");
        if(source(s,InputDevice.SOURCE_KEYBOARD)) b.append(" KLAVYE");
        return b.toString();
    }
    private boolean isPad(InputDevice d) {
        return d!=null&&(d.supportsSource(GAMEPAD)||d.supportsSource(JOYSTICK));
    }
    private String deviceText(InputDevice d) {
        if(d==null)return "cihaz bilinmiyor";
        return String.format(Locale.US,"#%d %s | VID:%04x PID:%04x | %s",d.getId(),d.getName(),d.getVendorId(),d.getProductId(),sourceText(d.getSources()));
    }
    private int dp(int n){return (int)(n*getResources().getDisplayMetrics().density+.5f);}
    private TextView txt(LinearLayout parent,String s,int size,int color,boolean mono) {
        TextView t=new TextView(this);
        t.setText(s);t.setTextSize(size);t.setTextColor(color);
        if(mono)t.setTypeface(Typeface.MONOSPACE);
        t.setPadding(0,dp(2),0,dp(2));t.setFocusable(false);
        parent.addView(t,new LinearLayout.LayoutParams(-1,-2));
        return t;
    }
    @Override public void onCreate(Bundle b){
        super.onCreate(b);
        p=getSharedPreferences("local_diagnostics",MODE_PRIVATE);
        count=p.getInt("count",0);lastKey=p.getString("last",lastKey);lastLoss=p.getString("loss",lastLoss);
        String old=p.getString("history","");
        for(String x:old.split("\\n"))if(!x.isEmpty())history.add(x);
        LinearLayout root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(22),dp(12),dp(22),dp(12));root.setBackgroundColor(0xff07111e);
        txt(root,"OYUN KOLU TESTİ — Sadece bu ekran",27,0xfff2f5ff,false).setTypeface(null,Typeface.BOLD);
        txt(root,"Tek alıcı takılıyken önce yön tuşuna, sonra A / B / X / Y'ye ayrı ayrı basın.",17,0xffcbd5e1,false);
        txt(root,"YouTube açılırsa kumandayla geri dönün ve başka kol tuşuna basmadan bu ekranın fotoğrafını çekin.",16,0xfff2be62,false);
        txt(root,"ALGILANAN CİHAZLAR (ID / VID / PID / KAYNAK)",17,0xff7dd3fc,false);
        devices=txt(root,"",15,Color.WHITE,true);
        txt(root,"SON TUŞ — Uygulamaya ulaşan gerçek Android olayı",18,0xff7dd3fc,false);
        last=txt(root,lastKey,20,0xff9ff6b1,true);
        analog=txt(root,"Analog: hareket bekleniyor",14,0xffcbd5e1,true);
        focus=txt(root,lastLoss,14,0xfff2be62,false);
        txt(root,"SON 6 OLAY (basış/bırakış ve odak)",16,0xff7dd3fc,false);
        ScrollView scroll=new ScrollView(this);
        historyView=new TextView(this);historyView.setTextColor(0xffe2e8f0);historyView.setTextSize(14);historyView.setTypeface(Typeface.MONOSPACE);
        scroll.addView(historyView);
        root.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
        txt(root,"Çıkmak için TV kumandasında GERİ veya HOME. İnternet ve özel izin yok.",13,0xff94a3b8,false);
        setContentView(root);
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN|View.SYSTEM_UI_FLAG_HIDE_NAVIGATION|View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
        manager=(InputManager)getSystemService(Context.INPUT_SERVICE);
        if(manager!=null)manager.registerInputDeviceListener(this,null);
        started=true;refreshDevices();refreshHistory();
    }
    private void refreshDevices(){
        if(devices==null)return;
        StringBuilder s=new StringBuilder();int n=0, omitted=0;
        for(int id:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(id);if(d==null||d.isVirtual())continue;
            if(!isPad(d)&&!d.supportsSource(InputDevice.SOURCE_KEYBOARD)&&!d.supportsSource(InputDevice.SOURCE_DPAD))continue;
            if(n>=4){omitted++;continue;}
            if(n++>0)s.append("\n");
            s.append(deviceText(d));
        }
        if(n==0)s.append("Uygulamaya bildirilen kol / klavye yok.");
        if(omitted>0)s.append("\n+").append(omitted).append(" başka giriş cihazı");
        devices.setText(s);
    }
    private void add(String x){
        history.addLast(x);while(history.size()>6)history.removeFirst();
        refreshHistory();
    }
    private void refreshHistory(){
        if(historyView==null)return;
        StringBuilder s=new StringBuilder();for(String x:history){if(s.length()>0)s.append("\n");s.append(x);}
        historyView.setText(s);
        if(last!=null)last.setText(lastKey);
        if(focus!=null)focus.setText(lastLoss);
        if(p!=null)p.edit().putInt("count",count).putString("last",lastKey).putString("loss",lastLoss).putString("history",s.toString()).apply();
    }
    @Override public boolean dispatchKeyEvent(KeyEvent e){
        if(!started)return super.dispatchKeyEvent(e);
        InputDevice d=e.getDevice();int k=e.getKeyCode();
        if(e.getAction()==KeyEvent.ACTION_DOWN&&e.getRepeatCount()==0){
            count++;
            lastKey=String.format(Locale.US,"#%d BAS %s (%d) | scan:%d\nCihaz #%d • olay kaynağı %s",count,KeyEvent.keyCodeToString(k),k,e.getScanCode(),e.getDeviceId(),sourceText(e.getSource()))+"\n"+deviceText(d);
            add(String.format(Locale.US,"#%d BAS %s(%d) scan:%d d:%d %s",count,KeyEvent.keyCodeToString(k),k,e.getScanCode(),e.getDeviceId(),sourceText(e.getSource())));
        }else if(e.getAction()==KeyEvent.ACTION_UP){
            add(String.format(Locale.US,"BIRAK %s(%d) scan:%d d:%d",KeyEvent.keyCodeToString(k),k,e.getScanCode(),e.getDeviceId()));
        }
        // Ordinary remote Back, volume/power/home keep their normal behavior.
        // All other *delivered foreground events* are consumed for this test,
        // with no attempt to intercept globally or to launch/remap anything.
        if(k==KeyEvent.KEYCODE_HOME||k==KeyEvent.KEYCODE_POWER||k==KeyEvent.KEYCODE_VOLUME_UP||k==KeyEvent.KEYCODE_VOLUME_DOWN||k==KeyEvent.KEYCODE_VOLUME_MUTE||(k==KeyEvent.KEYCODE_BACK&&!isPad(d)))return super.dispatchKeyEvent(e);
        return true;
    }
    @Override public boolean dispatchGenericMotionEvent(MotionEvent e) {
        if(started && (source(e.getSource(),JOYSTICK)||source(e.getSource(),GAMEPAD))){
            long now=android.os.SystemClock.uptimeMillis();
            if(now-lastAxisTime>150){
                lastAxisTime=now;
                analog.setText(String.format(Locale.US,"Analog d:#%d X:%+.2f Y:%+.2f RX:%+.2f RY:%+.2f L2:%.2f R2:%.2f",e.getDeviceId(),e.getAxisValue(MotionEvent.AXIS_X),e.getAxisValue(MotionEvent.AXIS_Y),e.getAxisValue(MotionEvent.AXIS_Z),e.getAxisValue(MotionEvent.AXIS_RZ),e.getAxisValue(MotionEvent.AXIS_LTRIGGER),e.getAxisValue(MotionEvent.AXIS_RTRIGGER)));
            }
            return true;
        }
        return super.dispatchGenericMotionEvent(e);
    }
    @Override public void onWindowFocusChanged(boolean has){
        super.onWindowFocusChanged(has);
        if(!started)return;
        if(!has){lastLoss="ODAK KAYBI: son alınan BAS #"+count+" — başka uygulama açılmış olabilir.";add("ODAK KAYBI, son BAS #"+count);}
        else{refreshDevices();add("ODAK GERİ, son BAS #"+count);}
    }
    @Override protected void onResume(){super.onResume();if(started){refreshDevices();refreshHistory();}}
    @Override protected void onDestroy(){if(manager!=null)manager.unregisterInputDeviceListener(this);super.onDestroy();}
    @Override public void onInputDeviceAdded(int id){refreshDevices();add("CİHAZ EKLENDİ #"+id);}
    @Override public void onInputDeviceRemoved(int id){refreshDevices();add("CİHAZ ÇIKTI #"+id);}
    @Override public void onInputDeviceChanged(int id){refreshDevices();add("CİHAZ DEĞİŞTİ #"+id);}
}
