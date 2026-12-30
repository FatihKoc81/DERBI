package com.fatihkoc.controllerdiagnostics;
import android.app.*;
import android.content.*;
import android.hardware.input.InputManager;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
import java.util.*;
/** User-selected foreground HID session, no Bluetooth commands, permissions or synthetic input. */
public final class T3SessionActivity extends Activity implements InputManager.InputDeviceListener {
    final Handler ui=new Handler(Looper.getMainLooper());
    final T3SessionClock clock=new T3SessionClock();
    final Runnable tick=new Runnable(){public void run(){refresh();if(running)ui.postDelayed(this,1000);}};
    InputManager manager;
    TextView selected,status,activity,code;
    Button start,stop,choose;
    CheckBox keep;
    String descriptor="",name="";
    int deviceId=-1,vendor,product,number;
    boolean running,connected,reconnectAllowed;
    int losses,reconnections;
    final int bg=0xff10171e,teal=0xff42e8d4,white=0xffedf4f6;
    long now(){return SystemClock.elapsedRealtime();}
    TextView label(String s,int size,int color){TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);t.setPadding(8,8,8,8);return t;}
    Button button(String s,Runnable action){Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setFocusable(true);b.setOnClickListener(v->action.run());return b;}
    static String hint(InputDevice d){return d.getName().toUpperCase(Locale.ROOT).matches(".*(?:^|[^A-Z0-9])T3(?:[^A-Z0-9]|$).*")?" • T3 adayı (isim)":"";}
    @Override public void onCreate(Bundle state){super.onCreate(state);manager=(InputManager)getSystemService(INPUT_SERVICE);
        ScrollView scroll=new ScrollView(this);scroll.setFillViewport(true);scroll.setBackgroundColor(bg);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(24,18,24,20);scroll.addView(page);setContentView(scroll);
        page.addView(label("T3 Bluetooth • 30 dakika tanılama",26,teal));
        page.addView(label("Kolu Android Bluetooth ayarlarında eşleştirin. Bu profil gerçek Android girişlerini izler; T3 modeli ve bağlantı türü cihaz adına bakılarak kesin doğrulanamaz.",16,white));
        page.addView(button("Bluetooth ayarlarını aç",()->{try{startActivity(new Intent(Settings.ACTION_BLUETOOTH_SETTINGS));}catch(ActivityNotFoundException ex){new AlertDialog.Builder(this).setMessage("TV/telefon Ayarlar > Bluetooth veya Kumandalar ve aksesuarlar bölümünden eşleştirin.").setPositiveButton("Tamam",null).show();}}));
        choose=button("T3 olarak kullanılacak gerçek kolu seç",this::pick);page.addView(choose);
        selected=label("Kol seçilmedi",17,teal);page.addView(selected);
        keep=new CheckBox(this);keep.setText("Oturum sırasında ekranı açık tut (isteğe bağlı)");keep.setTextColor(white);keep.setChecked(false);page.addView(keep);
        start=button("30 dakikalık oturumu başlat",this::begin);page.addView(start);
        stop=button("Oturumu bitir",()->end("Kullanıcı durdurdu"));page.addView(stop);
        status=label("",18,white);page.addView(status);
        activity=label("",17,white);page.addView(activity);
        code=label("Henüz giriş alınmadı.",16,teal);page.addView(code);
        page.addView(label("Ekranın açık kalması yalnız telefon/TV için geçerlidir. Kolun donanım uyku süresi değişmez; yapay tuş veya Bluetooth komutu gönderilmez. Ayrılma Android giriş listesinden ölçülür, kablosuz bağlantının fiziksel durumu değildir.",15,0xffe0aa69));
        page.addView(label("Kapanırsa LED ve pili/şarjı kontrol edin. Kolu normal biçimde açın veya Android Bluetooth ayarlarından bağlayın. Başka bir kol seçiliyken otomatik eşleme yapılmaz.",15,white));
        page.addView(button("Ana ekrana dön",this::finish));
        stop.setEnabled(false);start.setEnabled(false);refresh();
    }
    @Override protected void onResume(){super.onResume();manager.registerInputDeviceListener(this,ui);refresh();}
    @Override protected void onPause(){if(running)end("Ön plandan ayrıldınız; oturum sona erdi");manager.unregisterInputDeviceListener(this);super.onPause();}
    @Override protected void onDestroy(){ui.removeCallbacks(tick);getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);super.onDestroy();}
    void pick(){if(running)return;ArrayList<InputDevice> list=GamepadIdentity.connected();if(list.isEmpty()){new AlertDialog.Builder(this).setMessage("Gerçek oyun kolu görünmüyor; eşleştirip tekrar deneyin.").setPositiveButton("Tamam",null).show();return;}
        String[] rows=new String[list.size()];for(int i=0;i<rows.length;i++){InputDevice d=list.get(i);rows[i]=GamepadIdentity.runtimeLabel(d)+hint(d)+" • "+DiagnosticDevices.capabilities(d);}
        new AlertDialog.Builder(this).setTitle("T3 profili için kolu doğrulayın").setItems(rows,(dlg,i)->{InputDevice d=list.get(i);descriptor=d.getDescriptor();name=d.getName();vendor=d.getVendorId();product=d.getProductId();number=d.getControllerNumber();deviceId=d.getId();connected=true;reconnectAllowed=true;int count=0;for(InputDevice c:GamepadIdentity.connected())if(same(c))count++;reconnectAllowed=count==1;refresh();}).setNegativeButton("Vazgeç",null).show();
    }
    boolean same(InputDevice d){return DiagnosticDevices.allowedDevice(d)&&descriptor.equals(d.getDescriptor())&&name.equals(d.getName())&&vendor==d.getVendorId()&&product==d.getProductId();}
    InputDevice find(){if(descriptor.isEmpty())return null;InputDevice d=InputDevice.getDevice(deviceId);if(same(d)){int count=0;for(InputDevice c:GamepadIdentity.connected())if(same(c))count++;if(count>1)reconnectAllowed=false;return d;}
        if(!reconnectAllowed)return null;
        InputDevice found=null;for(InputDevice candidate:GamepadIdentity.connected()){if(!same(candidate))continue;if(found!=null){reconnectAllowed=false;return null;}found=candidate;}
        if(found!=null){deviceId=found.getId();number=found.getControllerNumber();}return found;}
    void begin(){if(running||find()==null)return;losses=0;reconnections=0;connected=true;clock.begin(now());running=true;choose.setEnabled(false);keep.setEnabled(false);start.setEnabled(false);stop.setEnabled(true);
        if(keep.isChecked())getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);code.setText("Henüz giriş alınmadı.");ui.removeCallbacks(tick);tick.run();}
    void end(String why){running=false;clock.stop();ui.removeCallbacks(tick);getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);keep.setEnabled(true);choose.setEnabled(true);stop.setEnabled(false);start.setEnabled(find()!=null);status.setText(why+" • kayıp "+losses+" • yeniden görüldü "+reconnections);}
    void refresh(){if(selected==null)return;InputDevice d=find();boolean seen=d!=null;
        selected.setText(descriptor.isEmpty()?"Kol seçilmedi":"T3 profili (elle seçildi): "+name+" • Android ID "+deviceId+" • VID/PID "+vendor+"/"+product+" • "+(seen?"Android girişi bağlı":"Android girişi görünmüyor"));
        if(!running){start.setEnabled(seen);return;}if(!clock.active(now())){end("30 dakika tamamlandı");return;}
        if(seen!=connected){if(seen)reconnections++;else losses++;connected=seen;}
        long seconds=(clock.remain(now())+999)/1000;
        status.setText(String.format(Locale.ROOT,"Kalan %02d:%02d • kayıp %d • yeniden görüldü %d",seconds/60,seconds%60,losses,reconnections));
        long idle=clock.idle(now());activity.setText(idle<0?"Henüz gerçek tuş/eksen olayı alınmadı.":"Son gerçek giriş: "+idle/1000+" sn önce");
    }
    boolean origin(InputDevice d){return running&&clock.active(now())&&d!=null&&d.getId()==deviceId&&same(d);}
    @Override public boolean dispatchKeyEvent(KeyEvent event){
        if(origin(event.getDevice())&&KeyEvent.isGamepadButton(event.getKeyCode())){if(event.getAction()==KeyEvent.ACTION_DOWN&&event.getRepeatCount()==0){clock.event(now());code.setText(DiagnosticDevices.describe(event));refresh();}return true;}
        return super.dispatchKeyEvent(event);}
    @Override public boolean dispatchGenericMotionEvent(MotionEvent event){if(origin(event.getDevice())&&event.isFromSource(InputDevice.SOURCE_JOYSTICK)&&event.getAction()==MotionEvent.ACTION_MOVE){
        clock.event(now());code.setText("Gerçek eksen • X="+event.getAxisValue(MotionEvent.AXIS_X)+" Y="+event.getAxisValue(MotionEvent.AXIS_Y)+" RX="+event.getAxisValue(MotionEvent.AXIS_RX)+" RY="+event.getAxisValue(MotionEvent.AXIS_RY));refresh();return true;}
        return super.dispatchGenericMotionEvent(event);}
    @Override public void onInputDeviceAdded(int i){refresh();}
    @Override public void onInputDeviceChanged(int i){refresh();}
    @Override public void onInputDeviceRemoved(int i){if(i==deviceId)deviceId=-1;refresh();}
}
