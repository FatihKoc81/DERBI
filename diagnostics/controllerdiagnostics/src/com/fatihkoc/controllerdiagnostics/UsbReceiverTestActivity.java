package com.fatihkoc.controllerdiagnostics;

import android.app.*;
import android.content.*;
import android.hardware.usb.*;
import android.os.*;
import android.graphics.Color;
import android.widget.*;
import java.nio.ByteBuffer;
import java.util.*;
import java.util.concurrent.TimeoutException;

/** Explicitly selected, bounded foreground-only USB HID diagnostic; no mapping or logging. */
public final class UsbReceiverTestActivity extends Activity {
    private static final String PERMISSION="com.fatihkoc.controllerdiagnostics.test.USB_DIAGNOSTIC_PERMISSION";
    private UsbManager manager;
    private TextView status, inventory;
    private Button choose, permission, run, force, stop;
    private volatile boolean foreground;
    private String chosenName;
    private int chosenDeviceId=-1, chosenInterface=-1;
    private boolean forceReady;
    private Session active;
    private boolean registered;
    private final BroadcastReceiver receiver = new BroadcastReceiver(){
        @Override public void onReceive(Context context,Intent intent){
            if(!foreground)return;
            if(PERMISSION.equals(intent.getAction())){
                UsbDevice device=intent.getParcelableExtra(UsbManager.EXTRA_DEVICE);
                if(device!=null&&chosenName!=null&&chosenName.equals(device.getDeviceName())
                        &&device.getDeviceId()==chosenDeviceId&&manager.hasPermission(device)&&selected()!=null){
                    status.setText("İzin doğrulandı. Ham testi başlatabilirsiniz.");
                }else status.setText("USB erişim izni verilmedi veya alıcı değişti.");
                refresh();
            } else if(UsbManager.ACTION_USB_DEVICE_DETACHED.equals(intent.getAction())){
                UsbDevice device=intent.getParcelableExtra(UsbManager.EXTRA_DEVICE);
                if(device!=null&&chosenName!=null&&chosenName.equals(device.getDeviceName())){
                    halt("USB alıcı ayrıldı. Test durduruldu."); clearSelection(); refresh();
                }
            }
        }
    };
    private TextView label(String text,int size){
        TextView t=new TextView(this);t.setText(text);t.setTextSize(size);t.setTextColor(Color.WHITE);
        t.setPadding(12,12,12,12);return t;
    }
    private Button button(LinearLayout l,String name,Runnable click){
        Button b=new Button(this);b.setAllCaps(false);b.setText(name);b.setFocusable(true);
        b.setOnClickListener(v->click.run());l.addView(b);return b;
    }
    @Override public void onCreate(Bundle state){
        super.onCreate(state);manager=(UsbManager)getSystemService(USB_SERVICE);
        ScrollView sc=new ScrollView(this);sc.setFillViewport(true);
        LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);l.setPadding(28,22,28,22);
        l.setBackgroundColor(0xff10171e);sc.addView(l);setContentView(sc);
        l.addView(label("USB alıcı ham testi",28));
        l.addView(label("Sadece VID 2064 / PID 571 saf oyun kolu HID arayüzleri. Klavye, medya ve sistem arayüzleri kapsam dışı. Bu test tuş eşlemez; özel erişim sırasında kol geçici olarak normal çalışmayabilir. TV'nin kendi kumandasını hazır tutun.",17));
        status=label("",19);l.addView(status);
        inventory=label("",16);l.addView(inventory);
        button(l,"USB görünürlüğünü yenile (izin istemez)",this::refresh);
        choose=button(l,"USB alıcı ve arayüz seç",this::pick);
        permission=button(l,"Seçili alıcı için Android USB izni",this::request);
        run=button(l,"Sürücü ayırmadan ham testi başlat",()->start(false));
        force=button(l,"Geçici sürücü ayırarak test",()->new AlertDialog.Builder(this)
            .setTitle("Özel USB arayüz testi")
            .setMessage("Android oyun kolu sürücüsü geçici olarak ayrılabilir. Diğer uygulamalarda bu kol çalışmayabilir. Test 20 saniyede, geri çıkınca veya durdurunca kapanır. Sürücü geri bağlanmazsa USB alıcıyı fiziksel çıkarıp takın. Yalnız seçili ve doğrulanmış saf gamepad arayüzü açılır.")
            .setNegativeButton("Vazgeç",null).setPositiveButton("20 saniye test et",(d,w)->force.postDelayed(()->start(true),250)).show());
        stop=button(l,"Testi durdur",()->halt("Test durduruldu. USB bağlantısı kapatıldı."));
        button(l,"Ana ekrana dön",this::finish);
        IntentFilter filter=new IntentFilter(PERMISSION);filter.addAction(UsbManager.ACTION_USB_DEVICE_DETACHED);
        try{if(Build.VERSION.SDK_INT>=33)registerReceiver(receiver,filter,Context.RECEIVER_NOT_EXPORTED);else registerReceiver(receiver,filter);registered=true;}catch(RuntimeException ignored){}
        status.setText("Bir alıcı seçin.");refresh();
    }
    @Override protected void onResume(){super.onResume();foreground=true;refresh();}
    @Override protected void onPause(){foreground=false;halt("Test durduruldu. USB bağlantısı kapatıldı.");super.onPause();}
    @Override public void onWindowFocusChanged(boolean focus){super.onWindowFocusChanged(focus);if(!focus&&active!=null)halt("Odak kayboldu; test durduruldu.");}
    @Override protected void onDestroy(){halt("Test kapatıldı.");if(registered)unregisterReceiver(receiver);super.onDestroy();}
    private static UsbEndpoint endpoint(UsbInterface i){
        int count=0;UsbEndpoint found=null;
        for(int j=0;j<i.getEndpointCount();j++){UsbEndpoint e=i.getEndpoint(j);
            if(e.getType()==UsbConstants.USB_ENDPOINT_XFER_INT&&e.getDirection()==UsbConstants.USB_DIR_IN){count++;found=e;}
            else return null; // fail closed: no output or other endpoint types
        }
        return UsbGamepadReport.interfaceShape(i.getInterfaceClass(),i.getInterfaceSubclass(),i.getInterfaceProtocol(),i.getAlternateSetting(),count)?found:null;
    }
    private static final class Target{
        final UsbDevice device;final UsbInterface iface;final UsbEndpoint endpoint;
        Target(UsbDevice d,UsbInterface i,UsbEndpoint e){device=d;iface=i;endpoint=e;}
    }
    private List<Target> targets(){
        ArrayList<Target> result=new ArrayList<>();
        if(manager==null||Build.VERSION.SDK_INT<26)return result;
        try{for(UsbDevice d:manager.getDeviceList().values()){
            if(!UsbGamepadReport.receiver(d.getVendorId(),d.getProductId()))continue;
            for(int j=0;j<d.getInterfaceCount();j++){
                UsbInterface i=d.getInterface(j);UsbEndpoint e=endpoint(i);
                if(e!=null)result.add(new Target(d,i,e));
            }
        }}catch(RuntimeException ignored){}
        return result;
    }
    private Target selected(){
        for(Target t:targets())if(t.device.getDeviceId()==chosenDeviceId&&t.device.getDeviceName().equals(chosenName)&&t.iface.getId()==chosenInterface)return t;
        return null;
    }
    private void clearSelection(){chosenName=null;chosenDeviceId=-1;chosenInterface=-1;forceReady=false;}
    /** Public USB descriptor metadata only. No permission request/open/claim. */
    private String readInventory(){
        String feature=getPackageManager().hasSystemFeature(android.content.pm.PackageManager.FEATURE_USB_HOST)?"var":"yok";
        if(Build.VERSION.SDK_INT<26)return "USB Host özelliği: "+feature+" • Android 8+ gerekli.";
        if(manager==null)return "USB Host özelliği: "+feature+" • UsbManager kullanılamıyor.";
        try{
            Map<String,UsbDevice> all=manager.getDeviceList();
            int match=0,allowed=0;StringBuilder shape=new StringBuilder();
            for(UsbDevice d:all.values()){
                if(!UsbGamepadReport.receiver(d.getVendorId(),d.getProductId()))continue;
                match++;
                for(int j=0;j<d.getInterfaceCount();j++){
                    UsbInterface i=d.getInterface(j);boolean candidate=endpoint(i)!=null;if(candidate)allowed++;
                    if(shape.length()<700)shape.append("\nArayüz ").append(i.getId())
                        .append(" • sınıf ").append(i.getInterfaceClass()).append('/')
                        .append(i.getInterfaceSubclass()).append('/').append(i.getInterfaceProtocol())
                        .append(" • uç nokta ").append(i.getEndpointCount())
                        .append(candidate?" • ön filtre uygun":" • kapsam dışı");
                }
            }
            StringBuilder result=new StringBuilder("USB Host özelliği: ").append(feature)
                .append(" • Host tarafından görünen aygıt: ").append(all.size())
                .append("\nVID 2064/PID 571: ").append(match).append(" • Uygun ön filtreli arayüz: ").append(allowed);
            if(all.isEmpty())result.append("\nAndroid giriş cihazı, UsbManager tarafından uygulamaya görünmeyebilir. USB ham erişimi mümkün değil.");
            else if(match==0)result.append("\nHedef alıcı UsbManager listesinde yok. Başka aygıtlara erişim istenmez.");
            else if(allowed==0)result.append("\nHedef aygıt görüldü fakat güvenli HID ön filtresine uygun arayüz yok.");
            else result.append("\nSadece seçilen uygun arayüz, ayrı Android USB izni sonrası rapor tanımıyla doğrulanabilir.");
            return result.append(shape).toString();
        }catch(RuntimeException ex){return "USB Host özelliği: "+feature+" • USB aygıt listesi okunamadı; hiçbir aygıta erişim istenmedi.";}
    }
    private void refresh(){
        if(status==null)return;
        inventory.setText(readInventory());
        List<Target> list=targets();Target t=selected();
        boolean idle=active==null;
        choose.setEnabled(idle&&foreground&&!list.isEmpty());
        if(list.isEmpty()&&idle)status.setText(Build.VERSION.SDK_INT<26?"Ham test Android 8 veya üzerini gerektirir.":"Uyumlu USB alıcı bulunamadı");
        permission.setEnabled(idle&&foreground&&t!=null&&registered);
        run.setEnabled(idle&&foreground&&t!=null&&manager.hasPermission(t.device));
        force.setEnabled(idle&&foreground&&forceReady&&t!=null&&manager.hasPermission(t.device));
        stop.setEnabled(!idle);
    }
    private void pick(){
        List<Target> list=targets();if(list.isEmpty()){refresh();return;}
        String[] items=new String[list.size()];
        for(int i=0;i<items.length;i++)items[i]="USB alıcı "+(list.get(i).device.getDeviceId())+" • HID arayüz "+list.get(i).iface.getId();
        new AlertDialog.Builder(this).setTitle("Bir alıcı arayüzü seçin").setItems(items,(dialog,which)->{
            if(!foreground||active!=null)return;
            Target t=list.get(which);chosenName=t.device.getDeviceName();chosenDeviceId=t.device.getDeviceId();chosenInterface=t.iface.getId();forceReady=false;
            status.setText("Seçili "+items[which]+". Android izni gerektiğinde isteyin.");refresh();
        }).setNegativeButton("Vazgeç",null).show();
    }
    private void request(){
        Target t=selected();if(t==null||!foreground)return;
        if(manager.hasPermission(t.device)){status.setText("Bu alıcı için Android USB izni mevcut.");refresh();return;}
        try{
            Intent i=new Intent(PERMISSION).setPackage(getPackageName());
            PendingIntent p=PendingIntent.getBroadcast(this,1,i,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
            manager.requestPermission(t.device,p);
            status.setText("Android USB izin penceresini onaylayın; test kendiliğinden başlamaz.");
        }catch(RuntimeException ex){status.setText("Android USB izni istenemedi.");}
    }
    private void start(boolean detach){
        Target t=selected();
        if(!foreground||!hasWindowFocus()||active!=null||t==null||!manager.hasPermission(t.device)||detach&&!forceReady)return;
        forceReady=false;
        Session s=new Session(t,detach);active=s;status.setText("Yalnız seçili saf HID oyun kolu arayüzü doğrulanıyor.");refresh();
        new Thread(s::work,"controller-diagnostics-usb").start();
    }
    private void halt(String message){
        Session s=active;active=null;forceReady=false;if(s!=null)s.close();
        if(status!=null&&s!=null)status.setText(message);
        refresh();
    }
    private final class Session{
        final Target t;final boolean detach;volatile boolean closed;
        private UsbDeviceConnection connection;private UsbRequest request;private boolean claimed;
        Session(Target target,boolean force){t=target;detach=force;}
        synchronized boolean adopt(UsbDeviceConnection c){
            if(closed){c.close();return false;}connection=c;return true;
        }
        synchronized boolean claim(){
            if(closed||connection==null)return false;
            claimed=connection.claimInterface(t.iface,detach);return claimed;
        }
        synchronized boolean prepare(UsbRequest r){
            if(closed||connection==null){r.close();return false;}request=r;
            return r.initialize(connection,t.endpoint);
        }
        synchronized void close(){
            if(closed)return;closed=true;
            if(request!=null){try{request.cancel();}catch(RuntimeException ignored){}try{request.close();}catch(RuntimeException ignored){}}
            if(connection!=null){if(claimed)try{connection.releaseInterface(t.iface);}catch(RuntimeException ignored){}try{connection.close();}catch(RuntimeException ignored){}}
        }
        void show(String message){
            runOnUiThread(()->{if(active==this&&foreground&&!closed)status.setText(message);});
        }
        void work(){
            String finish="Ham test tamamlandı; USB bağlantısı kapatıldı.";boolean offerForce=false;
            try{
                if(!foreground||closed||selected()==null)return;
                UsbDeviceConnection c=manager.openDevice(t.device);
                if(c==null){finish="USB bağlantısı açılamadı.";return;}
                if(!adopt(c))return;
                int n=UsbGamepadReport.lengthForInterface(c.getRawDescriptors(),t.iface.getId());
                if(n<1){finish="HID tanımı okunamadı; hiçbir arayüz sahiplenilmedi.";return;}
                byte[] descriptor=new byte[n];
                if(c.controlTransfer(0x81,6,0x2200,t.iface.getId(),descriptor,n,350)!=n){finish="HID rapor tanımı okunamadı; özel erişim açılmadı.";return;}
                UsbGamepadReport.Layout layout=UsbGamepadReport.parse(descriptor);
                if(layout.maxBytes()>t.endpoint.getMaxPacketSize()||t.endpoint.getMaxPacketSize()>1024){
                    finish="HID paket boyutu uygun değil; arayüz açılmadı.";return;
                }
                if(!claim()){offerForce=!detach&&!closed;finish=offerForce?"Oyun kolu HID doğrulandı; Android sürücüsü arayüzü kullanıyor. Dilerseniz ayrı onayla geçici özel testi açın.":"Özel USB arayüzü açılamadı.";return;}
                UsbRequest r=new UsbRequest();if(!prepare(r)){finish="USB okuma hazırlığı başarısız.";return;}
                ByteBuffer b=ByteBuffer.allocateDirect(t.endpoint.getMaxPacketSize());
                long deadline=SystemClock.elapsedRealtime()+(detach?20000:30000);
                boolean pending=false;int decoded=0;Map<String,Integer> last=null;
                show("Ham test başladı. Kol üzerindeki bir tuşa basın. Test telefon/TV tuşlarını değiştirmez.");
                while(!closed&&foreground&&SystemClock.elapsedRealtime()<deadline){
                    if(!manager.getDeviceList().containsKey(t.device.getDeviceName()))break;
                    if(!pending){b.clear();if(!r.queue(b))break;pending=true;}
                    UsbRequest completed;
                    try{completed=c.requestWait(200);}catch(TimeoutException ex){continue;}
                    if(completed!=r)break;pending=false;
                    int count=b.position();if(count<1||count>b.capacity())continue;
                    byte[] bytes=new byte[count];b.flip();b.get(bytes);
                    Map<String,Integer> values=layout.decode(bytes,count);
                    if(values!=null){decoded++;if(!values.equals(last)){last=values;show("Ham oyun kolu • "+values.toString());}}
                }
                if(decoded==0)finish="Ham test tamamlandı. Doğrulanmış oyun kolu raporu gelmedi; bağlantı kapatıldı.";
                else finish="Ham oyun kolu raporu alındı; test kapatıldı. "+last;
            }catch(IllegalArgumentException ex){finish="Saf oyun kolu HID tanımı doğrulanamadı. Klavye/medya/karma arayüzler açılmaz.";}
             catch(RuntimeException ex){finish="USB testi güvenli biçimde durduruldu.";}
            finally{
                close(); final String message=finish;final boolean canForce=offerForce;
                runOnUiThread(()->{if(active==this){active=null;forceReady=canForce&&selected()!=null;status.setText(message);refresh();}});
            }
        }
    }
}
