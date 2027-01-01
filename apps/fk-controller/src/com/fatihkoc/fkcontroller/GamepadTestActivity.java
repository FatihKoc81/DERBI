package com.fatihkoc.fkcontroller;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.graphics.Color;
import android.view.*;
import android.widget.*;
import java.util.*;

/** Explicit foreground-only test. No global injection or USB access; only Android
 * KeyEvent/MotionEvent actually delivered to this activity. */
public final class GamepadTestActivity extends Activity {
    SharedPreferences p; GamepadVisual visual;TextView identity,status,details,bigCode;Button toggle;
    ScrollView detailScroll;InputDevice active;String lastDown="",lastUp="";final HashMap<String,Float> liveAxes=new HashMap<>();
    boolean wasPaused=false; int chosenId=-1, waiting=-1; final String[] measured=new String[4]; final String[] target={"Yön + yukarı","Sol analog yukarı","A tuşu","Sağ analog aşağı"}; TextView comparison;
    final ArrayDeque<String> history=new ArrayDeque<>();
    static final int HISTORY_LIMIT=16;
    final int teal=0xff37ead2,white=0xffedf4f6,bg=0xff10171e;
    TextView label(String text,int size,int color){
        TextView v=new TextView(this);v.setText(text);v.setTextSize(size);v.setTextColor(color);v.setPadding(8,6,8,6);return v;
    }
    Button button(String s,View.OnClickListener listener){Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setOnClickListener(listener);return b;}
    @Override public void onCreate(Bundle state){
        super.onCreate(state);p=getSharedPreferences("map",MODE_PRIVATE);p.edit().putBoolean("enabled",false).apply();MapperService.cancelCapture("Görsel test başladı.");MapperService.stopGuard();
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(18,10,18,10);page.setBackgroundColor(bg);
        page.addView(label("Görsel oyun kolu testi",25,teal));
        identity=label("Bir oyun kolu tuşuna basın veya analog kolu hareket ettirin.",18,white);page.addView(identity);
        status=label("Eşleme kapalı • Yalnız Android'in bu ekrana gönderdiği gerçek girişler gösterilir.",16,teal);page.addView(status);
        bigCode=label("Bir tuşa basın veya çubuğu oynatın: kodu burada büyük görürsünüz.",22,0xffffd54f);page.addView(bigCode);
        visual=new GamepadVisual(this);page.addView(visual,new LinearLayout.LayoutParams(-1,0,1));
        page.addView(label("Yön: DPAD veya HAT; sol X/Y, sağ Z/RZ veya RX/RY. X/Y fiziksel yön/çubuk ayrımını tek başına kanıtlamaz. DİĞER KOD bir tuş değildir.",14,white));
        comparison=label("Girdi karşılaştır: fiziksel hareketi kendiniz seçip ayrı ayrı ölçün.",14,teal);page.addView(comparison);
        page.addView(button("Girdi karşılaştır",v->comparePick()));
        LinearLayout controls=new LinearLayout(this);controls.setOrientation(LinearLayout.HORIZONTAL);
        toggle=button("Ham kodlar / ayrıntı",v->{
            boolean open=detailScroll.getVisibility()!=View.VISIBLE;detailScroll.setVisibility(open?View.VISIBLE:View.GONE);
            toggle.setText(open?"Ayrıntıyı gizle":"Ham kodlar / ayrıntı");if(open)refreshDetails();
        });
        controls.addView(toggle,new LinearLayout.LayoutParams(0,-2,1));
        controls.addView(button("Ana ekrana dön",v->finish()),new LinearLayout.LayoutParams(0,-2,1));page.addView(controls);
        detailScroll=new ScrollView(this);details=label("",14,white);detailScroll.addView(details);
        int h=(int)(getResources().getDisplayMetrics().density*150);page.addView(detailScroll,new LinearLayout.LayoutParams(-1,h));detailScroll.setVisibility(View.VISIBLE);toggle.setText("Ayrıntıyı gizle");
        setContentView(page);
        InputDevice selected=GamepadIdentity.selected(p);if(selected!=null)useDevice(selected);
        refreshDetails();
    }
    void useDevice(InputDevice device){
        if(active!=null&&active.getId()==device.getId()&&active.getDescriptor().equals(device.getDescriptor()))return;
        active=device;lastDown="";lastUp="";liveAxes.clear();visual.choose(device);if(chosenId>=0&&chosenId!=device.getId()){Arrays.fill(measured,null);waiting=-1;chosenId=-1;}
        identity.setText(GamepadIdentity.runtimeLabel(device)+" • "+MapperService.capabilities(device)+" • VID "+device.getVendorId()+" / PID "+device.getProductId());
    }
    @Override protected void onPause(){
        super.onPause();wasPaused=true;waiting=-1;history.clear();lastDown="";lastUp="";liveAxes.clear();
        if(visual!=null){visual.pressed.clear();visual.axes.clear();visual.update();}
    }
    @Override protected void onStop(){super.onStop();if(!isChangingConfigurations())finish();}
    @Override protected void onResume(){
        super.onResume();if(wasPaused&&status!=null)status.setText("Test ekranından çıkıldı; TV bir kısayolu Android'den önce işlemiş olabilir. Eşleme kapalı.");
        wasPaused=false;
    }
    // A matching receiver or Android joystick source must never drive controls here.
    // Even generic keyboard-shaped events from that VID/PID are blocked.
    static boolean receiver(InputDevice d){return d!=null&&UsbGamepadReport.receiver(d.getVendorId(),d.getProductId());}
    static boolean identifiedRemote(InputDevice d){
        if(!MapperService.physical(d)||receiver(d)||MapperService.allowedDevice(d))return false;
        String n=d.getName()==null?"":d.getName().toLowerCase(Locale.ROOT);
        if(n.contains("virtual")||n.contains("gamepad")||n.contains("joystick"))return false;
        return MapperService.receiverName(n)||n.contains("remote")
            ||n.contains("kumanda")||(n.contains("tcl")&&n.contains("rc"));
    }
    void comparePick(){new AlertDialog.Builder(this).setTitle("Ölçülecek fiziksel hareketi seçin").setItems(target,(d,i)->{waiting=i;if(active!=null)chosenId=active.getId();comparison.setText("Önce kolu ortaya alın; şimdi yalnız "+target[i]+" uygulayın.");}).setNegativeButton("Vazgeç",null).show();}
    void capture(String signature){if(waiting<0||signature.isEmpty())return;if(chosenId<0&&active!=null)chosenId=active.getId();measured[waiting]=signature;waiting=-1;StringBuilder s=new StringBuilder();for(int i=0;i<4;i++)if(measured[i]!=null)s.append(target[i]).append(": ").append(measured[i]).append(" • ");for(int i=0;i<4;i+=2)if(measured[i]!=null&&measured[i+1]!=null)s.append(target[i]).append(" / ").append(target[i+1]).append(measured[i].equals(measured[i+1])?" AYNI KOD: kol bu ikisini aynı tuş olarak gönderiyor, hiçbir uygulama ayıramaz. ":" FARKLI KOD: ayrılabilir, ayrı görev verilebilir. ");comparison.setText(s.toString());}
    boolean selected(InputDevice d){return MapperService.allowedDevice(d)&&(waiting<0||chosenId<0||d.getId()==chosenId);}
    void note(String line){if(history.size()>=HISTORY_LIMIT)history.removeFirst();history.addLast(line);}
    @Override public boolean dispatchKeyEvent(KeyEvent e){
        InputDevice d=e.getDevice();
        if(selected(d)&&(e.getAction()==KeyEvent.ACTION_DOWN||e.getAction()==KeyEvent.ACTION_UP)){
            useDevice(d);visual.key(e);
            String edge=e.getAction()==KeyEvent.ACTION_DOWN?"DOWN":"UP",desc=MapperService.describe(e);
            String codes=" • Kod "+e.getKeyCode()+" / Tarama "+e.getScanCode()+" / Kaynak 0x"+Integer.toHexString(e.getSource());
            if(e.getAction()==KeyEvent.ACTION_DOWN){lastDown=edge+" • "+desc+codes;if(e.getRepeatCount()==0){note("ID "+d.getId()+" • "+desc+codes);capture("KEY "+e.getKeyCode()+"/SCAN "+e.getScanCode()+"/SRC 0x"+Integer.toHexString(e.getSource()));}}
            else lastUp=edge+" • "+desc+codes;
            String name=visual.labelFor(e.getKeyCode());
            if(e.getAction()==KeyEvent.ACTION_DOWN)bigCode.setText("TUŞ: "+KeyEvent.keyCodeToString(e.getKeyCode()).replace("KEYCODE_","")+"   •   Android kodu "+e.getKeyCode()+"   •   Tarama kodu "+e.getScanCode());
            status.setText(name+(e.getAction()==KeyEvent.ACTION_DOWN?" basıldı.":" bırakıldı.")+" • ID "+d.getId()+codes+" • Eşleme kapalı");
            refreshDetails();return true; // foreground only: do not let the visual test operate its own buttons
        }
        if(identifiedRemote(d)||((d==null||d.isVirtual())&&e.getKeyCode()==KeyEvent.KEYCODE_BACK))return super.dispatchKeyEvent(e);
        // Unknown/virtual input cannot click/focus/exit the diagnostic. Do not record unrelated keyboard or media content.
        return true;
    }
    @Override public boolean dispatchGenericMotionEvent(MotionEvent e){
        InputDevice d=e.getDevice();
        if(selected(d)&&e.getAction()==MotionEvent.ACTION_MOVE&&(e.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK){
            useDevice(d);visual.motion(e);
            TreeSet<String> changed=new TreeSet<>();StringBuilder raw=new StringBuilder();for(InputDevice.MotionRange r:d.getMotionRanges())if((r.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK){int axis=r.getAxis();String n=MotionEvent.axisToString(axis);float vv=e.getAxisValue(axis),cc=visual.center(axis);Float before=liveAxes.get(n);if(before==null||Math.abs(vv-before)>.03f){raw.append(n).append("=").append(String.format(Locale.US,"%.2f",vv)).append(" ");if(Math.abs(cc)>.5f)changed.add(n+(cc<0?"-":"+"));}liveAxes.put(n,vv);}
            if(!changed.isEmpty())bigCode.setText("ÇUBUK / EKSEN: "+android.text.TextUtils.join(", ",changed).replace("AXIS_","")+"   (tuş değil, gerçek eksen)  •  "+d.getName()+" VID "+d.getVendorId()+" PID "+d.getProductId());
            if(!changed.isEmpty())capture("AXIS "+android.text.TextUtils.join(",",changed)+"/SRC 0x"+Integer.toHexString(e.getSource()));
            if(raw.length()>0)note("MOTION ID "+d.getId()+" • SRC 0x"+Integer.toHexString(e.getSource())+" • "+raw);
            status.setText("Gerçek eksen • ID "+d.getId()+" • SRC 0x"+Integer.toHexString(e.getSource())+" • "+raw);refreshDetails();return true;
        }
        if(identifiedRemote(d))return super.dispatchGenericMotionEvent(e);
        return true;
    }
    void refreshDetails(){
        if(detailScroll==null||detailScroll.getVisibility()!=View.VISIBLE)return;
        if(active==null){details.setText("Android henüz oyun kolu olayı bildirmedi.");return;}
        StringBuilder b=new StringBuilder(GamepadIdentity.runtimeLabel(active)+" • Desteklenen kaynak 0x"+Integer.toHexString(active.getSources())+"\n");
        ArrayList<String> keys=new ArrayList<>();
        int[] codes={KeyEvent.KEYCODE_BUTTON_A,KeyEvent.KEYCODE_BUTTON_B,KeyEvent.KEYCODE_BUTTON_X,KeyEvent.KEYCODE_BUTTON_Y,
            KeyEvent.KEYCODE_BUTTON_L1,KeyEvent.KEYCODE_BUTTON_L2,KeyEvent.KEYCODE_BUTTON_R1,KeyEvent.KEYCODE_BUTTON_R2,
            KeyEvent.KEYCODE_BUTTON_THUMBL,KeyEvent.KEYCODE_BUTTON_THUMBR,KeyEvent.KEYCODE_BUTTON_START,KeyEvent.KEYCODE_BUTTON_SELECT,KeyEvent.KEYCODE_BUTTON_MODE,
            KeyEvent.KEYCODE_DPAD_UP,KeyEvent.KEYCODE_DPAD_DOWN,KeyEvent.KEYCODE_DPAD_LEFT,KeyEvent.KEYCODE_DPAD_RIGHT,KeyEvent.KEYCODE_DPAD_CENTER,KeyEvent.KEYCODE_ENTER,
            KeyEvent.KEYCODE_BUTTON_1,KeyEvent.KEYCODE_BUTTON_2,KeyEvent.KEYCODE_BUTTON_3,KeyEvent.KEYCODE_BUTTON_4,KeyEvent.KEYCODE_BUTTON_5,KeyEvent.KEYCODE_BUTTON_6,
            KeyEvent.KEYCODE_BUTTON_7,KeyEvent.KEYCODE_BUTTON_8,KeyEvent.KEYCODE_BUTTON_9,KeyEvent.KEYCODE_BUTTON_10,KeyEvent.KEYCODE_BUTTON_11,KeyEvent.KEYCODE_BUTTON_12,
            KeyEvent.KEYCODE_BUTTON_13,KeyEvent.KEYCODE_BUTTON_14,KeyEvent.KEYCODE_BUTTON_15,KeyEvent.KEYCODE_BUTTON_16};
        try{boolean[] supported=active.hasKeys(codes);for(int i=0;i<codes.length;i++)if(supported[i])keys.add(KeyEvent.keyCodeToString(codes[i]));}catch(RuntimeException ignored){}
        b.append("Android'in bildirdiği bilinen tuş sayısı: ").append(keys.size()).append(" • ").append(android.text.TextUtils.join(", ",keys)).append("\n");
        b.append(lastDown.isEmpty()?"DOWN: henüz ulaşmadı":lastDown).append("\n").append(lastUp.isEmpty()?"UP: henüz ulaşmadı":lastUp).append("\n");
        String fmt="%.2f";java.util.Locale locale=java.util.Locale.US;
        Set<Integer> seen=new HashSet<>();
        for(InputDevice.MotionRange r:active.getMotionRanges()){
            if((r.getSource()&InputDevice.SOURCE_JOYSTICK)!=InputDevice.SOURCE_JOYSTICK)continue;
            int axis=r.getAxis();seen.add(axis);String name=MotionEvent.axisToString(axis);
            b.append(name).append(" [").append(String.format(locale,fmt,r.getMin())).append(", ").append(String.format(locale,fmt,r.getMax())).append("]");
            Float v=liveAxes.get(name);b.append(" = ").append(v==null?"henüz olay yok":String.format(locale,fmt,v)).append(" • Kaynak 0x").append(Integer.toHexString(r.getSource())).append("\n");
        }
        int[] typical={MotionEvent.AXIS_X,MotionEvent.AXIS_Y,MotionEvent.AXIS_Z,MotionEvent.AXIS_RX,MotionEvent.AXIS_RY,MotionEvent.AXIS_RZ,
            MotionEvent.AXIS_HAT_X,MotionEvent.AXIS_HAT_Y,MotionEvent.AXIS_LTRIGGER,MotionEvent.AXIS_RTRIGGER,MotionEvent.AXIS_BRAKE,MotionEvent.AXIS_GAS};
        ArrayList<String> missing=new ArrayList<>();for(int n:typical)if(!seen.contains(n))missing.add(MotionEvent.axisToString(n));
        b.append("Android tarafından bildirilmeyen standart eksenler: ").append(android.text.TextUtils.join(", ",missing)).append("\n");
        b.append("Son ").append(HISTORY_LIMIT).append(" oyun kolu tuş basımı / eksen (sistem ataması yok):\n");
        if(history.isEmpty())b.append("Henüz tuş yok.\n");
        else for(String line:history)b.append(line).append("\n");
        b.append("Aynı Android eksenine birleşen fiziksel hareketler ayrıştırılamaz. Z/RZ ve RX/RY ayrı ham eksenlerdir. Bu test uygulama içindedir; sistem genelinde tuş eşlemez.");
        details.setText(b.toString());
    }
}
