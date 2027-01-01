package com.fatihkoc.fkcontroller;
import android.app.*;
import android.content.*;
import android.os.*;
import android.provider.Settings;
import android.graphics.Color;
import android.view.*;
import android.widget.*;
import java.util.*;
public class MainActivity extends Activity {
    SharedPreferences p; LinearLayout page, rows; TextView state, info, motion, devicesStatus, guardInfo;
    Handler h=new Handler(); String current=""; long nextDeviceRefresh=0;
    final HashSet<String> foregroundHeld=new HashSet<>();
    // The learned event belongs to the service process, not to one Activity.
    // Do not reopen an old assignment when a mapped Home/Back recreates this UI.
    static long shown=0;
    // Easy TV setup: 0 off, 1 waiting for A (Tamam), 2 waiting for B (Geri).
    static int wizardStep=0; static long wizardSeen=0;
    TextView easyInfo, health; Button gameToggle, healthFix; long notReadySince=0;
    final int teal=0xff37ead2, white=Color.WHITE;
    @Override public void onCreate(Bundle b){super.onCreate(b);p=getSharedPreferences("map",MODE_PRIVATE);MapperService.repairLegacySelection(p);build();if(getIntent()!=null&&getIntent().getBooleanExtra("ask_consent",false))h.post(this::requestConsent);}
    @Override protected void onResume(){super.onResume();h.removeCallbacks(tick);h.post(tick);}
    @Override protected void onPause(){foregroundHeld.clear();wizardStep=0;MapperService.cancelCapture("Ekran kapandı ve tuş filtresinden olay alınmadı. TV kısayolu önce çalışmış olabilir; başka bir tuş deneyin.");h.removeCallbacks(tick);super.onPause();}
    final Runnable tick=new Runnable(){public void run(){
        MapperService.expireCapture();MapperService.expireGuard(p);if(guardInfo!=null)setTextIfChanged(guardInfo,MapperService.guardStatus);
        long now=android.os.SystemClock.elapsedRealtime();
        if(now>=nextDeviceRefresh){
            nextDeviceRefresh=now+1000;
            if(MapperService.repairLegacySelection(p))refresh();
            updateDeviceStatus();
            InputDevice selected=selectedGamepad();
            String signature=selected==null?"":selected.getId()+":"+GamepadIdentity.profile(selected)+":"+GamepadIdentity.profileUnique(selected);
            if(!signature.equals(current)){current=signature;refresh();}
        }
        boolean up=MapperService.isReady();
        boolean enabled=serviceEnabled();
        boolean consent=p.getBoolean("consent",false);
        boolean mapping=p.getBoolean("enabled",false);
        String access=up?"● Erişilebilirlik açık":enabled?"◌ Erişilebilirlik etkin, hizmet bağlanıyor":"○ Erişilebilirlik kapalı";
        String active=mapping&&consent?(up?"Eşleme açık":"Eşleme bekliyor"):"Eşleme kapalı";
        setTextIfChanged(state,access+"   |   "+active);
        setTextIfChanged(info,MapperService.capturing()?(MapperService.learning?"Tanıtmak istediğiniz seçili kol tuşuna bir kez basın.":MapperService.captureAll?"Herhangi bir gerçek oyun kolunun tuşuna basın (10 saniye).":"Test için seçili kol tuşuna bir kez basın (10 saniye)."):(MapperService.captureStatus.isEmpty()?"Bir tuş tanıtın veya tuş testi yapın.":MapperService.captureStatus));
        tickWizard();tickHealth(up,enabled,consent,mapping);
        if(MapperService.learnedAt>shown){
            shown=MapperService.learnedAt;String id=MapperService.learnedId;InputDevice chosen=selectedGamepad();
            if(!id.isEmpty()&&chosen!=null&&chosen.getId()==MapperService.learnedDeviceId&&GamepadIdentity.profileUnique(chosen))edit(id,MapperService.learnedLabel);
        }
        h.postDelayed(this,350);
    }};
    void setTextIfChanged(TextView t,String s){if(!s.contentEquals(t.getText()))t.setText(s);}
    LinearLayout vertical(){LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);return l;}
    TextView label(String s,int size,int color){TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);t.setPadding(8,8,8,8);return t;}
    Button button(String name,Runnable r){Button b=new Button(this);b.setText(name);b.setAllCaps(false);b.setFocusable(true);b.setOnClickListener(v->r.run());return b;}
    void build(){
        ScrollView sc=new ScrollView(this);sc.setFillViewport(true);sc.setBackgroundColor(0xff10171e);
        page=vertical();page.setPadding(28,20,28,24);sc.addView(page);setContentView(sc);
        page.addView(label("FK Controller  •  Oyun kolu eşleme",30,teal));
        page.addView(label("Android TV ve telefon  |  Sürüm 1.0.1  |  Ücretsiz, çevrimdışı",16,white));
        state=label("",19,teal);page.addView(state);
        devicesStatus=label("",18,white);page.addView(devicesStatus);
        health=label("",18,0xffff8a65);page.addView(health);
        healthFix=button("Erişilebilirlikte Controller'ı yeniden aç",this::openAccessibilitySettings);healthFix.setVisibility(View.GONE);page.addView(healthFix);
        page.addView(label("Kolay kurulum",22,teal));
        easyInfo=label("TV'de A seçsin, B geri gitsin. Oyuna girince kol oyunun kendi tuşlarıyla çalışır.",17,white);page.addView(easyInfo);
        page.addView(button("TV İÇİN HAZIRLA  (A = Seç, B = Geri)",this::startWizard));
        page.addView(button("TUŞA BAS, NE YAPSIN SEÇ",this::learnKey));
        gameToggle=button("",()->{boolean v=!p.getBoolean("game_pause",true);p.edit().putBoolean("game_pause",v).apply();updateGameToggle();msg(v?"Oyun açılınca eşleme durur.":"Eşleme oyunlarda da çalışır.");});
        updateGameToggle();page.addView(gameToggle);
        page.addView(label("Sağ çubuk X veya A gibi çalışıyorsa kolun ortasındaki ANALOG (bazı kollarda MODE) düğmesine basın. Işığı yanınca sağ çubuk ayrı çalışır.",15,0xffe0aa69));
        page.addView(label("Gelişmiş ayarlar",20,white));
        page.addView(button("1. Erişilebilirlik ayarlarını aç",this::requestConsent));
        page.addView(button("2. USB / Bluetooth kolunu seç",this::choose));
        page.addView(button("GÖRSEL OYUN KOLU TESTİ",()->{
            MapperService.cancelCapture("Görsel test başladı.");MapperService.stopGuard();
            p.edit().putBoolean("enabled",false).apply();
            startActivity(new Intent(this,GamepadTestActivity.class));
        }));
        page.addView(button("USB ALICI HAM TESTİ",()->{
            MapperService.cancelCapture("USB ham testi başladı.");MapperService.stopGuard();
            p.edit().putBoolean("enabled",false).apply();
            startActivity(new Intent(this,UsbReceiverTestActivity.class));
        }));
        page.addView(button("3. Tuş tanıt ve görev ata",this::learnKey));
        page.addView(button("Tuş testi (atama yapmaz)",()->{
            if(!p.getBoolean("consent",false)){requestConsent();return;}
            if(!MapperService.isReady()){msg("Önce Android erişilebilirlik hizmetini açın.");return;}
            if(!ensureConnectedGamepad()){return;}
            MapperService.beginCapture(false,selectedGamepad(),false);
            info.setText("10 saniye içinde seçili koldaki tuşa basın.");
        }));
        page.addView(button("Hangi koldan geliyor? (atama yapmaz)",()->{
            if(!p.getBoolean("consent",false)){requestConsent();return;}
            if(!MapperService.isReady()){msg("Önce Android erişilebilirlik hizmetini açın.");return;}
            if(connectedGamepads().isEmpty()){choose();return;}
            MapperService.beginCapture(false,null,true);
            info.setText("Bir oyun kolu tuşuna basın. Gerçek Android ID ve tuş kodu gösterilir; görev atanmaz.");
        }));
        page.addView(button("Eşlemeyi AÇ / KAPAT",()->{boolean v=!p.getBoolean("enabled",false);if(v&&!p.getBoolean("consent",false)){requestConsent();return;}if(v&&!ensureConnectedGamepad()){return;}if(v&&!GamepadIdentity.profileUnique(selectedGamepad())){msg("Aynı kimlikli cihazlar güvenle ayrıştırılamıyor.");return;}p.edit().putBoolean("enabled",v).apply();msg(v?"Eşleme açık":"Eşleme kapalı");}));
        info=label("Bir tuş tanıtın.",18,teal);page.addView(info);
        motion=label("Joystick: kolu veya L2/R2 tetiğini hareket ettirin. Android ID ve eksenler ön planda gösterilir.",16,white);page.addView(motion);
        page.addView(label("Tuş atamaları",22,white));rows=vertical();page.addView(rows);
        page.addView(button("Tüm atamaları temizle",()->new AlertDialog.Builder(this).setMessage("Seçili kolun tüm eşlemeleri silinsin mi?").setNegativeButton("Vazgeç",null).setPositiveButton("Sil",(d,w)->{InputDevice selected=selectedGamepad();if(selected==null||!GamepadIdentity.profileUnique(selected)){msg("Önce ayırt edilebilen bağlı bir kol seçin.");return;}GamepadIdentity.clearMappings(p,selected);refresh();}).show()));
        page.addView(button("Gizlilik ve izinleri geri çek",this::privacy));
        page.addView(label("Netflix / YouTube kısayol engeli (isteğe bağlı)",20,teal));
        guardInfo=label("Kısayol engeli kapalı.",16,white);page.addView(guardInfo);
        page.addView(button("Kısayol tuşunu öğren (10 saniye)",()->{
            if(!p.getBoolean("consent",false)){requestConsent();return;}
            if(!MapperService.isReady()||!ensureConnectedGamepad()||!GamepadIdentity.profileUnique(selectedGamepad())){msg("Önce erişilebilirliği ve ayırt edilebilir gerçek kolu seçin.");return;}
            MapperService.cancelCapture("Geçici engel öğreniliyor.");
            MapperService.learnGuard(selectedGamepad());guardInfo.setText(MapperService.guardStatus);
        }));
        page.addView(button("Öğrenilen tuşu 30 dakika engelle",()->new AlertDialog.Builder(this)
              .setTitle("Geçici kısayol engeli")
              .setMessage("Yalnız seçili kolda, erişilebilirlik filtresine gerçekten ulaşan öğrenilmiş kod engellenir. Aynı tuş oyunlara da iletilmez. TV önce işlerse bu uygulama durduramaz. 30 dakika sonra kapanır.")
              .setNegativeButton("Vazgeç",null).setPositiveButton("Engeli başlat",(d,w)->{msg(MapperService.enableGuard(p)?MapperService.guardStatus:"Önce tuşu öğrenin.");}).show()));
        page.addView(button("Geçici engeli durdur",()->{MapperService.stopGuard();msg(MapperService.guardStatus);}));
        page.addView(label("TV kısayolu kontrolü: X / A tuşları Netflix veya YouTube açıyorsa önce Tuş testi kullanın. Sistem filtresi olayı hiç görmezse Controller bu tuşu güvenli Android API’leriyle engelleyemez. Kolun alternatif tuşlarını veya varsa kendi Android/gamepad modunu kullanın.",15,0xffe0aa69));
        page.addView(label("DİKKAT: Seçtiğiniz cihazlarda yalnız atanmış tuşlar eşlenir. İkinci kolu da seçip tanıtabilirsiniz; diğer kumandalar değişmez. 290 ile 291 gibi aynı fiziksel kodu gönderen hareketler ayrıştırılamaz. Android 12'de analog eksenlerin sistem geneline yeniden atanması desteklenmez; Tamam, odaklanmış erişilebilir öğeye tıklar. Oyun motoruna tuş aktarımı henüz yok; normal tuşları normal bırakın.",15,0xffb8c7d2));
        refresh();updateDeviceStatus();
    }

    boolean readyToLearn(){
        if(!p.getBoolean("consent",false)){requestConsent();return false;}
        if(!MapperService.isReady()){msg(serviceEnabled()?"Hizmet henüz bağlanmadı. Biraz bekleyin.":"Önce Controller erişilebilirlik hizmetini etkinleştirin.");return false;}
        if(!ensureConnectedGamepad())return false;
        if(!GamepadIdentity.profileUnique(selectedGamepad())){msg("Aynı kimlik ve özellikli iki cihaz var. Kalıcı atama için birini ayırın.");return false;}
        return true;
    }
    void learnKey(){
        if(!readyToLearn())return;
        wizardStep=0;
        MapperService.beginCapture(true,selectedGamepad(),false);
        info.setText("Koldaki tuşa bir kez basın. Sonra ne yapacağını seçin.");
        easyInfo.setText("Koldaki tuşa bir kez basın (10 saniye).");
    }
    void wizardCapture(int action,String prompt){
        MapperService.beginCapture(true,selectedGamepad(),false);
        MapperService.wizardAction=action;
        wizardSeen=MapperService.wizardSavedAt;
        easyInfo.setText(prompt);info.setText(prompt);
    }
    void startWizard(){
        if(!readyToLearn())return;
        wizardStep=1;wizardCapture(4,"1/2  Kolda A tuşuna basın (alttaki tuş). Bu tuş SEÇ olacak.");
    }
    void tickWizard(){
        if(wizardStep==0)return;
        if(MapperService.wizardSavedAt>wizardSeen){
            if(wizardStep==1){wizardStep=2;wizardCapture(2,"2/2  Şimdi B tuşuna basın (sağdaki tuş). Bu tuş GERİ olacak.");refresh();return;}
            wizardStep=0;p.edit().putBoolean("enabled",true).apply();refresh();
            if(Build.VERSION.SDK_INT>=33&&checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=android.content.pm.PackageManager.PERMISSION_GRANTED)
                requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"},7);
            easyInfo.setText("Hazır. A seçer, B geri gider. Oyun açılınca eşleme kendiliğinden durur.");
            msg("TV ayarı hazır: A seç, B geri");return;
        }
        if(!MapperService.capturing()){
            wizardStep=0;easyInfo.setText("Tuş gelmedi. Tekrar deneyin. "+MapperService.captureStatus);
        }
    }
    static final String[][] OTHER_MAPPERS={{"flar2.homebutton","Button Mapper"},{"io.github.sds100.keymapper","Key Mapper"},{"io.github.sds100.keymapper.debug","Key Mapper"}};
    String otherMappers(){
        String enabled;try{enabled=Settings.Secure.getString(getContentResolver(),Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);}catch(SecurityException e){return "";}
        if(enabled==null)return "";
        ArrayList<String> found=new ArrayList<>();
        for(String item:enabled.split(":")){ComponentName c=ComponentName.unflattenFromString(item);if(c==null)continue;
            for(String[] m:OTHER_MAPPERS)if(m[0].equals(c.getPackageName())&&!found.contains(m[1]))found.add(m[1]);}
        return android.text.TextUtils.join(" ve ",found);
    }
    void tickHealth(boolean up,boolean enabled,boolean consent,boolean mapping){
        long now=android.os.SystemClock.elapsedRealtime();
        if(up||!enabled)notReadySince=0;else if(notReadySince==0)notReadySince=now;
        String warn="";boolean fix=false;
        if(consent&&mapping&&!enabled){
            long lost=p.getLong("svc_lost_at",0);
            warn="UYARI: Controller hizmeti kapalı, tuşlar şu an eşlenmiyor."+(lost>0?" Son kapanma: "+android.text.format.DateFormat.format("dd.MM HH:mm",lost)+".":"")+" TV veya Android izni kapatmış olabilir. Aşağıdaki düğmeyle Controller tuş eşleme'yi yeniden açın.";fix=true;
        }else if(enabled&&!up&&notReadySince>0&&now-notReadySince>5000){
            warn="UYARI: Erişilebilirlikte açık görünüyor ama hizmet çalışmıyor. TV hizmeti durdurmuş olabilir. Kapatıp yeniden açın.";fix=true;
        }
        String others=otherMappers();
        if(!others.isEmpty())warn+=(warn.isEmpty()?"":"\n")+others+" de açık. İki uygulama aynı tuşu yakalarsa biri bırakabilir. Controller'ı kullanacaksanız "+others+" erişilebilirlik iznini kapatın.";
        setTextIfChanged(health,warn);health.setVisibility(warn.isEmpty()?View.GONE:View.VISIBLE);
        int vis=fix?View.VISIBLE:View.GONE;if(healthFix.getVisibility()!=vis)healthFix.setVisibility(vis);
    }
    void updateGameToggle(){gameToggle.setText("Oyun açıkken eşlemeyi durdur: "+(p.getBoolean("game_pause",true)?"AÇIK":"KAPALI"));}
    InputDevice selectedGamepad(){
        return GamepadIdentity.selected(p);
    }
    ArrayList<InputDevice> connectedGamepads(){
        ArrayList<InputDevice> result=new ArrayList<>();
        for(int id:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(id);
            if(MapperService.allowedDevice(d))result.add(d);
        }
        // Prefer actual joystick capability, then gamepad; display consistently.
        result.sort((a,b)->{
            int ar=a.supportsSource(InputDevice.SOURCE_JOYSTICK)?0:1;
            int br=b.supportsSource(InputDevice.SOURCE_JOYSTICK)?0:1;
            if(ar!=br)return Integer.compare(ar,br);
            int names=a.getName().compareToIgnoreCase(b.getName());return names!=0?names:Integer.compare(a.getId(),b.getId());
        });
        return result;
    }
    void updateDeviceStatus(){
        ArrayList<InputDevice> list=connectedGamepads();
        InputDevice selected=selectedGamepad();
        String text;
        if(selected!=null)text="Bağlı oyun kolu: "+GamepadIdentity.runtimeLabel(selected)+" • "+MapperService.capabilities(selected)+" • "+GamepadIdentity.axesLabel(selected);
        else if(list.size()==1)text="1 oyun kolu bulundu: "+GamepadIdentity.runtimeLabel(list.get(0))+" • 2. düğmeyle seçin.";
        else if(list.size()>1)text=list.size()+" oyun kolu/giriş bulundu • 2. düğmeyle ID'yi seçin; Hangi koldan geliyor? ile test edin.";
        else text="Bağlı oyun kolu bulunamadı • Bluetooth/USB bağlantısını ve kol modunu kontrol edin.";
        if(selected==null&&!p.getString("device","").isEmpty())text+=" Eski seçim bağlı değil veya iki aynı kimlik ayırt edilemiyor.";
        if(selected!=null&&!GamepadIdentity.profileUnique(selected))text+=" • Kalıcı atama için birini ayırın.";
        setTextIfChanged(devicesStatus,text);
    }
    boolean ensureConnectedGamepad(){
        if(MapperService.repairLegacySelection(p))refresh();
        if(selectedGamepad()!=null)return true;
        choose();return false;
    }

    void requestConsent(){
        if(p.getBoolean("consent",false)){openAccessibilitySettings();return;}
        new AlertDialog.Builder(this).setTitle("FK Controller • Erişilebilirlik izni")
            .setMessage("FK Controller, siz uygulamada olmasanız bile seçtiğiniz oyun kolunun tuş kodlarını algılamak, atanmış kısayolu engellemek ve sizin belirlediğiniz Geri / Ana Sayfa / Tamam gibi işlemleri gerçekleştirmek için Android Erişilebilirlik hizmetini kullanır. Hangi koldan geliyor? testi yalnız siz başlattığınızda bağlı gerçek oyun kollarından tek tuşu geçici olarak gösterir; atama yapmaz. Tamam ataması, o anda odaklanmış erişilebilir öğeyi tıklamak için ekran öğesini geçici olarak inceler. Ekran metinleri, şifreler ve tuş geçmişi kaydedilmez. Yalnız sizin seçtiğiniz tuş atamaları cihazda saklanır; internet erişimi, veri aktarımı, reklam ve analiz yoktur. Onay vermezseniz genel eşleme çalışmaz. İzni uygulamadan veya Android ayarlarından istediğiniz an geri çekebilirsiniz.")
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
    static final String PRIVACY_URL="https://github.com/FatihKoc81/DERBI/blob/claude/fk-controller/apps/fk-controller/PRIVACY.md";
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
          .setMessage("FK Controller ücretsiz ve çevrimdışıdır. İnternet izni ve üçüncü taraf reklam/analiz SDK'sı bulunmaz. Seçtiğiniz cihaz ve tuş atamaları yalnız cihazınızda tutulur. Başka uygulamaların içerikleri kaydedilmez. İzni geri çekerek eşlemeyi hemen durdurabilirsiniz; cihazdaki atamaları ayrıca temizleyebilir veya uygulamayı kaldırabilirsiniz.")
          .setNegativeButton("Kapat",null)
          .setNeutralButton("Gizlilik politikası",(d,w)->openPrivacyPolicy())
          .setPositiveButton("İzni geri çek",(d,w)->{p.edit().putBoolean("consent",false).putBoolean("enabled",false).apply();MapperService.cancelCapture("İzin geri çekildi.");MapperService.stopGuard();if(android.os.Build.VERSION.SDK_INT>=24&&MapperService.instance!=null)MapperService.instance.disableSelf();else if(serviceEnabled())openAccessibilitySettings();msg("Eşleme ve izin onayı kapatıldı.");})
          .show();
    }
    void choose(){
        if(MapperService.repairLegacySelection(p))refresh();
        ArrayList<InputDevice> devs=connectedGamepads();ArrayList<String> names=new ArrayList<>();
        if(devs.isEmpty()){
            new AlertDialog.Builder(this).setTitle("Oyun kolu bulunamadı")
                .setMessage("TV'nin IR alıcısı, kumandası ve normal klavyesi oyun kolu değildir. Kolun USB/Bluetooth bağlantısını ve Android / Gamepad modunu kontrol edin; bağladıktan sonra tekrar deneyin.")
                .setPositiveButton("Tamam",null).show();return;
        }
        for(InputDevice d:devs)names.add(GamepadIdentity.runtimeLabel(d)+" • "+MapperService.capabilities(d)+" • "+GamepadIdentity.axesLabel(d)+" (VID "+d.getVendorId()+", PID "+d.getProductId()+")");
        new AlertDialog.Builder(this).setTitle("Yalnız gerçek oyun kolları").setItems(names.toArray(new String[0]),(dlg,i)->{
            InputDevice requested=devs.get(i),d=InputDevice.getDevice(requested.getId());
            if(!MapperService.allowedDevice(d)||!GamepadIdentity.sameRuntime(requested,d)){msg("Kol bağlantısı değişti. Yeniden seçin.");updateDeviceStatus();return;}
            GamepadIdentity.select(p,d);
            MapperService.cancelCapture("Yeni kol seçildi.");MapperService.stopGuard();
            MapperService.captureStatus="Seçili kol: "+GamepadIdentity.runtimeLabel(d)+". Önce Tuş testi (atama yapmaz) düğmesine basın.";
            refresh();updateDeviceStatus();msg(GamepadIdentity.runtimeLabel(d)+" seçildi.");
        }).setNegativeButton("Vazgeç",null).show();
    }
    void edit(String id,String desc){
        final InputDevice target=selectedGamepad();
        if(target==null||!GamepadIdentity.profileUnique(target)){msg("Önce ayırt edilebilen bağlı kolu seçin.");return;}
        int from=GamepadIdentity.mappingAction(p,target,id);
        ArrayList<String> a=new ArrayList<>(Arrays.asList(MapperService.ACTIONS));if(Build.VERSION.SDK_INT<33)a.subList(9,a.size()).clear();
        new AlertDialog.Builder(this).setTitle(desc+"\nGörev seçin").setSingleChoiceItems(a.toArray(new String[0]),from,(d,w)->{
            InputDevice actual=selectedGamepad();
            if(!GamepadIdentity.sameRuntime(target,actual)||!GamepadIdentity.profileUnique(actual)){d.dismiss();msg("Kol seçimi değişti; yeniden tanıtın.");return;}
            p.edit().putInt(GamepadIdentity.mapPrefix(actual)+id,w).apply();d.dismiss();refresh();msg(id+" → "+MapperService.ACTIONS[w]);
        }).setNegativeButton("Vazgeç",null).show();
    }
    void refresh(){
        rows.removeAllViews();InputDevice d=selectedGamepad();
        rows.addView(label("Seçili kol: "+(d==null?p.getString("name","Seçilmedi"):GamepadIdentity.runtimeLabel(d)),18,teal));
        if(d==null&&!p.getString("device","").isEmpty()){rows.addView(label("Bağlantı veya seçim doğrulanmadı; kayıtlı atamalar korunuyor.",16,white));return;}
        if(d!=null&&!GamepadIdentity.profileUnique(d)){rows.addView(label("Aynı kimlik ve özellikli iki cihaz; güvenli kalıcı atama yok.",16,white));return;}
        TreeMap<String,Integer> all=d==null?new TreeMap<>():GamepadIdentity.mappings(p,d);
        for(Map.Entry<String,Integer> e:all.entrySet()){String id=e.getKey();int n=e.getValue();if(n>=0&&n<MapperService.ACTIONS.length)rows.addView(button(id+"  →  "+MapperService.ACTIONS[n],()->edit(id,id)));}
        if(all.isEmpty())rows.addView(label("Henüz atama yok.",16,white));
    }
    void msg(String s){Toast.makeText(this,s,Toast.LENGTH_LONG).show();}
    // Foreground events are not proof that Android grants global interception.
    @Override public boolean dispatchKeyEvent(KeyEvent e){
        String key=e.getDeviceId()+":"+MapperService.key(e);
        if(e.getAction()==KeyEvent.ACTION_UP&&foregroundHeld.remove(key))return true;
        if(foregroundHeld.contains(key))return true;
        if(p.getBoolean("consent",false)&&MapperService.acceptsCapture(p,e)){
            MapperService.cancelCapture("Yalnız uygulama içinde alındı: "+MapperService.describe(e)+". Sistem genelinde eşleme doğrulanmadı; atama kaydedilmedi.");
            foregroundHeld.add(key);return true;
        }
        return super.dispatchKeyEvent(e);
    }
    @Override public boolean dispatchGenericMotionEvent(android.view.MotionEvent e){
        if((e.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK&&e.getAction()==MotionEvent.ACTION_MOVE){
            InputDevice d=e.getDevice();if(!MapperService.allowedDevice(d))return super.dispatchGenericMotionEvent(e);
            InputDevice chosen=selectedGamepad();
            boolean selected=chosen!=null&&chosen.getId()==d.getId();
            StringBuilder b=new StringBuilder("Hareket algılandı: "+GamepadIdentity.runtimeLabel(d)+(selected?" • Seçili":" • Diğer giriş"));
            b.append(" • GÖRSEL OYUN KOLU TESTİ ile kontrol edin.");
            motion.setText(b.toString());return true;
        }return super.dispatchGenericMotionEvent(e);
    }
}
