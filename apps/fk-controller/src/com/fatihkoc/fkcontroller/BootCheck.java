package com.fatihkoc.fkcontroller;
import android.app.*;
import android.content.*;
import android.os.Build;
import android.provider.Settings;

/** After a restart, only warns when the user had mapping on and Android left the service off.
 * An app cannot turn an accessibility service on by itself; the user does that in Settings. */
public final class BootCheck extends BroadcastReceiver {
    @Override public void onReceive(Context c,Intent i){
        if(i==null||!Intent.ACTION_BOOT_COMPLETED.equals(i.getAction()))return;
        SharedPreferences p=c.getSharedPreferences("map",Context.MODE_PRIVATE);
        if(!p.getBoolean("consent",false)||!p.getBoolean("enabled",false))return;
        if(enabled(c))return;
        if(Build.VERSION.SDK_INT>=33&&c.checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=android.content.pm.PackageManager.PERMISSION_GRANTED)return;
        NotificationManager nm=(NotificationManager)c.getSystemService(Context.NOTIFICATION_SERVICE);
        if(nm==null)return;
        Notification.Builder b;
        if(Build.VERSION.SDK_INT>=26){nm.createNotificationChannel(new NotificationChannel("health","FK Controller uyarıları",NotificationManager.IMPORTANCE_DEFAULT));b=new Notification.Builder(c,"health");}
        else b=new Notification.Builder(c);
        PendingIntent open=PendingIntent.getActivity(c,0,new Intent(c,MainActivity.class),Build.VERSION.SDK_INT>=23?PendingIntent.FLAG_IMMUTABLE:0);
        nm.notify(1,b.setSmallIcon(android.R.drawable.stat_notify_error).setContentTitle("FK Controller kapalı")
            .setContentText("Tuş eşleme çalışmıyor. Açmak için dokunun.").setContentIntent(open).setAutoCancel(true).build());
    }
    static boolean enabled(Context c){
        try{String s=Settings.Secure.getString(c.getContentResolver(),Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);
            ComponentName own=new ComponentName(c,MapperService.class);
            if(s!=null)for(String item:s.split(":"))if(own.equals(ComponentName.unflattenFromString(item)))return true;
        }catch(SecurityException ignored){}
        return false;
    }
}
