package com.fatihkoc.controllerdiagnostics;
import android.app.*;
import android.content.*;
import android.os.*;
import android.graphics.Color;
import android.hardware.input.InputManager;
import android.view.*;
import android.widget.*;
import java.util.*;
/** Foreground diagnostic dashboard. No service, global mappings, network, ads or persistent event history. */
public final class MainActivity extends Activity implements InputManager.InputDeviceListener {
    static String lastDiagnostic="";
    static final String PRIVACY_URL="https://github.com/FatihKoc81/DERBI/blob/candidate/controllerdiagnostics-inputfix-test-102/diagnostics/controllerdiagnostics/PRIVACY.md";
    LinearLayout page;TextView inventory,selection;InputManager manager;
    final int bg=0xff10171e,teal=0xff42e8d4,white=0xffedf4f6;
    TextView label(String s,int size,int color){TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);t.setPadding(8,8,8,8);return t;}
    Button button(String s,Runnable action){Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setFocusable(true);b.setOnClickListener(v->action.run());return b;}
    @Override public void onCreate(Bundle b){super.onCreate(b);manager=(InputManager)getSystemService(INPUT_SERVICE);
        ScrollView sc=new ScrollView(this);sc.setFillViewport(true);sc.setBackgroundColor(bg);
        page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(24,18,24,20);sc.addView(page);setContentView(sc);
        page.addView(label("Controller Diagnostics Test",29,teal));page.addView(label("Oyun kolu ve USB tanılama merkezi • 1.0.2 Girdi Test",18,white));
        page.addView(label("Yalnızca bu uygulama içinde gerçek Android girişlerini ölçer. Genel tuş eşleme varsayılan olarak kapalıdır; isteğe bağlı dar kısayol filtresi ayrı onay ister.",16,white));
        inventory=label("",17,white);page.addView(inventory);selection=label("",17,teal);page.addView(selection);
        page.addView(button("USB / Bluetooth oyun kolunu seç",this::choose));
        page.addView(button("T3 BLUETOOTH • 30 DAKİKA TEST",()->startActivity(new Intent(this,T3SessionActivity.class))));
        page.addView(button("GÖRSEL OYUN KOLU TESTİ",()->startActivity(new Intent(this,GamepadTestActivity.class))));
        page.addView(button("KISAYOL ENGELLE / TUŞ ÖĞREN",()->startActivity(new Intent(this,ShortcutGuardActivity.class))));
        page.addView(button("USB ALICI HAM TESTİ",()->startActivity(new Intent(this,UsbReceiverTestActivity.class))));
        page.addView(button("Cihaz listesini yenile",this::refresh));
        page.addView(button("Yerel tuş açıklamaları",this::explain));
        page.addView(button("Gizlilik bilgisi",this::privacy));
        page.addView(button("Ana ekrana çık",()->finishAndRemoveTask()));
        page.addView(label("TV'nin A/X kısayolları Android'e ulaşmadan işlenirse tanılama bunları göremez. Güvenli USB testinde sadece seçili, doğrulanmış oyun kolu arayüzü geçici olarak okunur.",15,0xffe0aa69));
        refresh();
    }
    @Override protected void onResume(){super.onResume();if(manager!=null)manager.registerInputDeviceListener(this,null);refresh();}
    @Override protected void onPause(){if(manager!=null)manager.unregisterInputDeviceListener(this);super.onPause();}
    @Override public void onInputDeviceAdded(int id){refresh();}
    @Override public void onInputDeviceRemoved(int id){refresh();}
    @Override public void onInputDeviceChanged(int id){refresh();}
    void refresh(){
        if(inventory==null)return;ArrayList<InputDevice> list=GamepadIdentity.connected();StringBuilder s=new StringBuilder("Gerçek oyun kolu/giriş: "+list.size());
        for(InputDevice d:list)s.append("\n• ").append(GamepadIdentity.runtimeLabel(d)).append(" • ").append(DiagnosticDevices.capabilities(d)).append(" • VID/PID ").append(d.getVendorId()).append('/').append(d.getProductId()).append(" • ").append(GamepadIdentity.axesLabel(d));
        if(list.isEmpty())s.append("\nUSB/Bluetooth bağlantısını veya kol modunu kontrol edin.");
        inventory.setText(s.toString());InputDevice selected=GamepadIdentity.selected();selection.setText((lastDiagnostic.isEmpty()?"":lastDiagnostic+"\n")+(selected==null?"Seçili giriş yok • test gelen ilk gerçek girişi gösterebilir.":"Seçili giriş: "+GamepadIdentity.runtimeLabel(selected)));
    }
    void choose(){ArrayList<InputDevice> list=GamepadIdentity.connected();if(list.isEmpty()){new AlertDialog.Builder(this).setMessage("Gerçek oyun kolu görünmüyor. Kolu bağlayıp yeniden deneyin.").setPositiveButton("Tamam",null).show();return;}
        String[] names=new String[list.size()];for(int i=0;i<names.length;i++)names[i]=GamepadIdentity.runtimeLabel(list.get(i))+" • "+DiagnosticDevices.capabilities(list.get(i));
        new AlertDialog.Builder(this).setTitle("Bir giriş seçin").setItems(names,(d,i)->{GamepadIdentity.select(list.get(i));refresh();}).setNegativeButton("Vazgeç",null).show();
    }
    void explain(){new AlertDialog.Builder(this).setTitle("Yerel tuşların anlamı").setMessage("Android A = BUTTON_A (96), B = BUTTON_B (97), X = BUTTON_X (99), Y = BUTTON_Y (100). Gerçek cihaz farklı kod gönderebilir. Görsel testte Android kodu, tarama kodu ve kaynak açıkça görünür. Ana Sayfa / Geri sistem davranışını değiştirmez; ana menüye kendi düğmesiyle dönülür.").setPositiveButton("Tamam",null).show();}
    void privacy(){new AlertDialog.Builder(this).setTitle("Gizlilik").setMessage("İnternet, reklam, hesap veya kalıcı tuş geçmişi yoktur. İsteğe bağlı Android kısayol filtresi yalnız açık onay ve seçili gerçek kolun öğrenilmiş tuşuyla çalışır. Test yalnız ön planda ve kullanıcı seçimiyle çalışır. USB izni Android tarafından istenir.").setNegativeButton("Kapat",null).setPositiveButton("Tam politika",(d,w)->{try{startActivity(new Intent(Intent.ACTION_VIEW,android.net.Uri.parse(PRIVACY_URL)));}catch(Exception ex){new AlertDialog.Builder(this).setMessage(PRIVACY_URL).setPositiveButton("Kapat",null).show();}}).show();}
}
