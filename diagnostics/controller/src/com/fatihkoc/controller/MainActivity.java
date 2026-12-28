package com.fatihkoc.controller;
import android.app.*;
import android.content.*;
import android.os.*;
import android.provider.Settings;
import android.graphics.Color;
import android.view.*;
import android.widget.*;
import java.util.*;
public class MainActivity extends Activity {
    SharedPreferences p; LinearLayout page, rows; TextView state, info, motion;
    Handler h=new Handler(); String current="";
    // The learned event belongs to the service process, not to one Activity.
    // Do not reopen an old assignment when a mapped Home/Back recreates this UI.
    static long shown=0;
    final int teal=0xff37ead2, white=Color.WHITE;
    @Override public void onCreate(Bundle b){super.onCreate(b);p=getSharedPreferences("map",MODE_PRIVATE);build();}
    @Override protected void onResume(){super.onResume();h.removeCallbacks(tick);h.post(tick);}
    @Override protected void onPause(){MapperService.cancelCapture("Ekran kapandı ve tuş filtresinden olay alınmadı. TV kısayolu önce çalışmış olabilir; başka bir tuş deneyin.");h.removeCallbacks(tick);super.onPause();}
    final Runnable tick=new Runnable(){public void run(){
        MapperService.expireCapture();
        boolean up=MapperService.isReady();
        boolean enabled=serviceEnabled();
        boolean consent=p.getBoolean("consent",false);
        boolean mapping=p.getBoolean("enabled",false);
        String access=up?"● Erişilebilirlik açık":enabled?"◌ Erişilebilirlik etkin, hizmet bağlanıyor":"○ Erişilebilirlik kapalı";
        String active=mapping&&consent?(up?"Eşleme açık":"Eşleme bekliyor"):"Eşleme kapalı";
        setTextIfChanged(state,access+"   |   "+active);
        setTextIfChanged(info,MapperService.capturing()?(MapperService.learning?"Tanıtmak istediğiniz kol tuşuna bir kez basın.":"Test için kol tuşuna bir kez basın (10 saniye)."):(MapperService.captureStatus.isEmpty()?"Bir tuş tanıtın veya tuş testi yapın.":MapperService.captureStatus));
        if(MapperService.learnedAt>shown){shown=MapperService.learnedAt;String id=MapperService.learnedId; if(!id.isEmpty())edit(id,MapperService.learnedLabel);}
        h.postDelayed(this,350);
    }};
    void setTextIfChanged(TextView t,String s){if(!s.contentEquals(t.getText()))t.setText(s);}
    LinearLayout vertical(){LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);return l;}
    TextView label(String s,int size,int color){TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);t.setPadding(8,8,8,8);return t;}
    Button button(String name,Runnable r){Button b=new Button(this);b.setText(name);b.setAllCaps(false);b.setFocusable(true);b.setOnClickListener(v->r.run());return b;}
    void build(){
        ScrollView sc=new ScrollView(this);sc.setFillViewport(true);sc.setBackgroundColor(0xff10171e);
        page=vertical();page.setPadding(28,20,28,24);sc.addView(page);setContentView(sc);
        page.addView(label("Controller  •  Oyun kolu eşleme",30,teal));
        page.addView(label("Android TV ve telefon  |  İç test 1.0.0  |  Ücretsiz, çevrimdışı",16,white));
        state=label("",19,teal);page.addView(state);
        page.addView(button("1. Erişilebilirlik ayarlarını aç",this::requestConsent));
        page.addView(button("2. USB / Bluetooth kolunu seç",this::choose));
        page.addView(button("3. Tuş tanıt ve görev ata",()->{
            if(!p.getBoolean("consent",false)){requestConsent();return;}
            if(!MapperService.isReady()){msg(serviceEnabled()?"Hizmet henüz bağlanmadı. Biraz bekleyin.":"Önce Controller erişilebilirlik hizmetini etkinleştirin.");return;}
            if(p.getString("device","").isEmpty()){choose();return;}
            MapperService.beginCapture(true);info.setText("Koldaki tuşa basın. Normal kumandayı kullanabilirsiniz.");
        }));
        page.addView(button("Tuş testi (atama yapmaz)",()->{
            if(!p.getBoolean("consent",false)){requestConsent();return;}
            if(!MapperService.isReady()){msg("Önce Android erişilebilirlik hizmetini açın.");return;}
            if(p.getString("device","").isEmpty()){choose();return;}
            MapperService.beginCapture(false);
            info.setText("10 saniye içinde denemek istediğiniz tuşa basın.");
        }));
        page.addView(button("Eşlemeyi AÇ / KAPAT",()->{boolean v=!p.getBoolean("enabled",false);if(v&&!p.getBoolean("consent",false)){requestConsent();return;}if(v&&p.getString("device","").isEmpty()){choose();return;}p.edit().putBoolean("enabled",v).apply();msg(v?"Eşleme açık":"Eşleme kapalı");}));
        info=label("Bir tuş tanıtın.",18,teal);page.addView(info);
        motion=label("Joystick: burada eksenleri hareket ettirin.",16,white);page.addView(motion);
        page.addView(label("Tuş atamaları",22,white));rows=vertical();page.addView(rows);
        page.addView(button("Tüm atamaları temizle",()->new AlertDialog.Builder(this).setMessage("Seçili kolun tüm eşlemeleri silinsin mi?").setNegativeButton("Vazgeç",null).setPositiveButton("Sil",(d,w)->{String prefix="map:"+p.getString("device","")+":";SharedPreferences.Editor ed=p.edit();for(String k:p.getAll().keySet())if(k.startsWith(prefix))ed.remove(k);ed.putBoolean("enabled",false).apply();refresh();}).show()));
        page.addView(button("Gizlilik ve izinleri geri çek",this::privacy));
        page.addView(label("TV kısayolu kontrolü: X / A tuşları Netflix veya YouTube açıyorsa önce Tuş testi kullanın. Sistem filtresi olayı hiç görmezse Controller bu tuşu güvenli Android API’leriyle engelleyemez. Kolun alternatif tuşlarını veya varsa kendi Android/gamepad modunu kullanın.",15,0xffe0aa69));
        page.addView(label("DİKKAT: Seçtiğiniz cihazlarda yalnız atanmış tuşlar eşlenir. İkinci kolu da seçip tanıtabilirsiniz; diğer kumandalar değişmez. 290 ile 291 gibi aynı fiziksel kodu gönderen hareketler ayrıştırılamaz. Android 12'de analog eksenlerin sistem geneline yeniden atanması desteklenmez; Tamam, odaklanmış erişilebilir öğeye tıklar. Oyun motoruna tuş aktarımı henüz yok; normal tuşları normal bırakın.",15,0xffb8c7d2));
        refresh();
    }

    void requestConsent(){
        if(p.getBoolean("consent",false)){openAccessibilitySettings();return;}
        new AlertDialog.Builder(this).setTitle("Controller • Erişilebilirlik izni")
            .setMessage("Controller, siz uygulamada olmasanız bile seçtiğiniz oyun kolunun tuş kodlarını algılamak, atanmış kısayolu engellemek ve sizin belirlediğiniz Geri / Ana Sayfa / Tamam gibi işlemleri gerçekleştirmek için Android Erişilebilirlik hizmetini kullanır. Tamam ataması, o anda odaklanmış erişilebilir öğeyi tıklamak için ekran öğesini geçici olarak inceler. Ekran metinleri, şifreler ve tuş geçmişi kaydedilmez. Yalnız sizin seçtiğiniz tuş atamaları cihazda saklanır; internet erişimi, veri aktarımı, reklam ve analiz yoktur. Onay vermezseniz genel eşleme çalışmaz. İzni uygulamadan veya Android ayarlarından istediğiniz an geri çekebilirsiniz.")
            .setNegativeButton("Şimdi değil",(d,w)->{})
            .setPositiveButton("Kabul et ve ayarları aç",(d,w)->{p.edit().putBoolean("consent",true).apply();openAccessibilitySettings();})
            .show();
    }
    // Only consider this app's own enabled component. An enabled setting is not
    // proof that Android has bound the service or granted key filtering.
    boolean serviceEnabled(){
        try {
            String enabled=Settings.Secure.getString(getContentResolver(),Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);
            ComponentName own=new ComponentName(this,MapperService.class);
            if(enabled!=null)for(String item:enabled.split(":"))if(own.equals(ComponentName.unflattenFromString(item)))return true;
        }catch(SecurityException ignored){}
        return false;
    }
    boolean trySettings(String action){
        try{startActivity(new Intent(action));return true;}
        catch(ActivityNotFoundException|SecurityException e){return false;}
    }
    void openAccessibilitySettings(){
        // Some Google TV builds do not export the standard accessibility intent.
        if(trySettings(Settings.ACTION_ACCESSIBILITY_SETTINGS))return;
        new AlertDialog.Builder(this)
            .setTitle("TV / telefon erişilebilirlik ayarları")
            .setMessage("Cihazınız doğrudan erişilebilirlik ekranını açmıyor. Kumandanızdan veya telefonunuzdan Ayarlar → Sistem (bazı cihazlarda Cihaz Tercihleri) → Erişilebilirlik → Hizmetler / İndirilen uygulamalar → Controller tuş eşleme yolunu izleyin. Açmak veya kapatmak tamamen sizin seçiminizdir. Menünün adı modele göre değişebilir. Genel ayarlar da açılmazsa cihazın kendi Ayarlar menüsünü kullanın.")
            .setNegativeButton("Kapat",null)
            .setPositiveButton("Genel ayarları aç",(d,w)->{if(!trySettings(Settings.ACTION_SETTINGS))msg("Cihazın kendi Ayarlar menüsünden Erişilebilirlik bölümünü açın.");})
            .show();
    }
    static final String PRIVACY_URL="https://github.com/FatihKoc81/DERBI/blob/controller-internal-v1/diagnostics/controller/PRIVACY.md";
    void openPrivacyPolicy(){
        try{startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(PRIVACY_URL)));}
        catch(ActivityNotFoundException|SecurityException ex){
            new AlertDialog.Builder(this).setTitle("Gizlilik politikası")
                .setMessage("Tarayıcı yok. Çevrimdışı gizlilik bilgileri uygulamadadır. Adresi telefonunuzdaki tarayıcıdan açabilirsiniz:\n"+PRIVACY_URL)
                .setPositiveButton("Kapat",null).show();
        }
    }
    void privacy(){
        new AlertDialog.Builder(this).setTitle("Gizlilik ve veri kullanımı")
          .setMessage("Controller ücretsiz ve çevrimdışıdır. İnternet izni ve üçüncü taraf reklam/analiz SDK'sı bulunmaz. Seçtiğiniz cihaz ve tuş atamaları yalnız cihazınızda tutulur. Başka uygulamaların içerikleri kaydedilmez. İzni geri çekerek eşlemeyi hemen durdurabilirsiniz; cihazdaki atamaları ayrıca temizleyebilir veya uygulamayı kaldırabilirsiniz.")
          .setNegativeButton("Kapat",null)
          .setNeutralButton("Gizlilik politikası",(d,w)->openPrivacyPolicy())
          .setPositiveButton("İzni geri çek",(d,w)->{p.edit().putBoolean("consent",false).putBoolean("enabled",false).apply();MapperService.cancelCapture("İzin geri çekildi.");if(android.os.Build.VERSION.SDK_INT>=24&&MapperService.instance!=null)MapperService.instance.disableSelf();else if(serviceEnabled())openAccessibilitySettings();msg("Eşleme ve izin onayı kapatıldı.");})
          .show();
    }
    void choose(){
        ArrayList<InputDevice> devs=new ArrayList<>();ArrayList<String> names=new ArrayList<>();
        for(int id:InputDevice.getDeviceIds()){InputDevice d=InputDevice.getDevice(id);if(MapperService.allowedDevice(d)){devs.add(d);names.add(d.getName()+"  (ID "+id+", VID "+d.getVendorId()+", PID "+d.getProductId()+")");}}
        if(devs.isEmpty()){msg("Takılı fiziksel kol bulunmadı.");return;}
        new AlertDialog.Builder(this).setTitle("Eşlenecek fiziksel cihaz").setItems(names.toArray(new String[0]),(dlg,i)->{
            InputDevice d=devs.get(i);p.edit().putString("device",d.getDescriptor()).putString("name",d.getName()).apply();MapperService.cancelCapture("Yeni kol seçildi.");refresh();msg(d.getName()+" seçildi. Önce tuş tanıtın.");
        }).setNegativeButton("Vazgeç",null).show();
    }
    void edit(String id,String desc){
        int from=p.getInt(MapperService.row(p.getString("device",""),id),0);
        ArrayList<String> a=new ArrayList<>(Arrays.asList(MapperService.ACTIONS));if(Build.VERSION.SDK_INT<33)a.subList(9,a.size()).clear();
        new AlertDialog.Builder(this).setTitle(desc+"\nGörev seçin").setSingleChoiceItems(a.toArray(new String[0]),from,(d,w)->{
            p.edit().putInt(MapperService.row(p.getString("device",""),id),w).apply();d.dismiss();refresh();msg(id+" → "+MapperService.ACTIONS[w]);
        }).setNegativeButton("Vazgeç",null).show();
    }
    void refresh(){
        rows.removeAllViews();rows.addView(label("Seçili kol: "+p.getString("name","Seçilmedi"),18,teal));
        String prefix="map:"+p.getString("device","")+":";TreeMap<String,Integer> all=new TreeMap<>();
        for(Map.Entry<String,?> e:p.getAll().entrySet())if(e.getKey().startsWith(prefix)&&e.getValue() instanceof Integer)all.put(e.getKey().substring(prefix.length()),(Integer)e.getValue());
        for(Map.Entry<String,Integer> e:all.entrySet()){String id=e.getKey();int n=e.getValue();if(n>=0&&n<MapperService.ACTIONS.length)rows.addView(button(id+"  →  "+MapperService.ACTIONS[n],()->edit(id,id)));}
        if(all.isEmpty())rows.addView(label("Henüz atama yok.",16,white));
    }
    void msg(String s){Toast.makeText(this,s,Toast.LENGTH_LONG).show();}
    // Foreground events are not proof that Android grants global interception.
    @Override public boolean dispatchKeyEvent(KeyEvent e){
        InputDevice d=e.getDevice();
        if(MapperService.capturing()&&e.getAction()==KeyEvent.ACTION_DOWN&&e.getRepeatCount()==0
              &&MapperService.allowedDevice(d)&&p.getString("device","").equals(MapperService.descriptor(d))){
            MapperService.cancelCapture("Yalnız uygulama içinde alındı: "+MapperService.describe(e)+". Sistem genelinde eşleme doğrulanmadı; atama kaydedilmedi.");
            return true;
        }
        return super.dispatchKeyEvent(e);
    }
    @Override public boolean dispatchGenericMotionEvent(android.view.MotionEvent e){
        if((e.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK&&e.getAction()==MotionEvent.ACTION_MOVE){
            StringBuilder b=new StringBuilder("Joystick ");InputDevice d=e.getDevice();
            if(d!=null)for(InputDevice.MotionRange r:d.getMotionRanges()){int axis=r.getAxis();if((r.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK)b.append(MotionEvent.axisToString(axis)).append("=").append(String.format(java.util.Locale.US,"%.2f",e.getAxisValue(axis))).append("  ");}
            motion.setText(b.toString());return true;
        }return super.dispatchGenericMotionEvent(e);
    }
}
