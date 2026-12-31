package com.fatihkoc.controllerdiagnostics;
import android.app.*;
import android.content.*;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
/** Explicit user-only settings and temporary, reversible guard. */
public final class ShortcutGuardActivity extends Activity {
 final Handler h=new Handler(Looper.getMainLooper()); TextView state,learned,selected; CheckBox consent; Spinner action;
 final Runnable tick=new Runnable(){public void run(){update();h.postDelayed(this,300);}};
 @Override protected void onCreate(Bundle b){super.onCreate(b);
 ScrollView sc=new ScrollView(this);sc.setFillViewport(true);LinearLayout p=new LinearLayout(this);p.setOrientation(LinearLayout.VERTICAL);p.setPadding(24,18,24,20);sc.addView(p);setContentView(sc);
 add(p,"Kısayol engelle / tuş öğren",24);
 add(p,"Yalnız seçili gerçek oyun kolunun tek öğrenilmiş Android key + scan + source olayı filtrelenir. Kumanda ve temel sistem tuşları geçer. Engellediğiniz tuş oyunlara da gitmez. TV'nin Android'den önce aldığı olay ve analog eksen engellenemez.",16);
 selected=add(p,"",17); state=add(p,"",18); learned=add(p,"",16);
 consent=new CheckBox(this);consent.setText("Bu geçici filtreyi seçili kol için istiyorum; tuşun oyuna gitmeyeceğini anladım");p.addView(consent);
 button(p,"Android erişilebilirlik ayarları",()->{try{startActivity(new Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS));}catch(ActivityNotFoundException e){new AlertDialog.Builder(this).setMessage("TV ayarlarından Erişilebilirlik > Controller kısayol filtresi bölümünü açın.").setPositiveButton("Tamam",null).show();}});
 button(p,"Tek tuşu öğren (10 saniye)",()->{if(!consent.isChecked()){state.setText("Önce açık onay");return;}if(!ShortcutGuardService.ready()){state.setText("Önce hizmeti Android ayarlarında açın");return;}ShortcutGuardService.instance.beginLearn(GamepadIdentity.selected());update();});
 action=new Spinner(this);action.setAdapter(new ArrayAdapter<String>(this,android.R.layout.simple_spinner_dropdown_item,new String[]{"Engelle","Ana sayfa","Geri"}));p.addView(action);
 button(p,"Öğrenilen tuşu 30 dakika etkinleştir",()->{if(!consent.isChecked()||!ShortcutGuardService.ready()){state.setText("Önce açık onay ve Android hizmeti gerekir");return;}ShortcutGuardService.instance.enableGuard(String.valueOf(action.getSelectedItem()));update();});
 button(p,"Filtreyi hemen kapat",()->{if(ShortcutGuardService.ready())ShortcutGuardService.instance.reset();consent.setChecked(false);update();});
 button(p,"Ana ekrana dön",this::finish);
 add(p,"Hizmet açık olsa da öğrenme veya etkin filtre yokken hiçbir tuş engellenmez. 30 dk sonra veya kol ayrılınca durur. Android izin vermezse işlem yapılamaz; başka hizmet aktifse Android yalnız bir key-filter'a izin verebilir. Tek, çift ve uzun basımın her tekrarı aynı seçili engelleme kuralına tabidir; başka tuş benzetimi yoktur.",14);
 update();
 }
 TextView add(LinearLayout p,String s,int size){TextView v=new TextView(this);v.setTextSize(size);v.setText(s);v.setPadding(8,7,8,7);p.addView(v);return v;}
 void button(LinearLayout p,String s,Runnable r){Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setOnClickListener(v->r.run());p.addView(b);}
 void update(){if(state==null)return;InputDeviceInfo();ShortcutGuardService s=ShortcutGuardService.instance;if(s!=null)s.tick();state.setText(ShortcutGuardService.state);learned.setText(ShortcutGuardService.observed.isEmpty()?"Öğrenilen olay yok":ShortcutGuardService.observed);}
 void InputDeviceInfo(){android.view.InputDevice d=GamepadIdentity.selected();selected.setText(d==null?"Ana menüden gerçek oyun kolunu seçin":"Seçili: "+GamepadIdentity.runtimeLabel(d));}
 @Override protected void onResume(){super.onResume();h.removeCallbacks(tick);tick.run();}
 @Override protected void onPause(){h.removeCallbacks(tick);if(ShortcutGuardService.ready())ShortcutGuardService.instance.cancelLearn();super.onPause();}
}
