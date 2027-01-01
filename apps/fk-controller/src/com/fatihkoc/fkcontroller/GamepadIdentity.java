package com.fatihkoc.fkcontroller;
import android.content.SharedPreferences;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;
import java.util.*;

/** Runtime IDs identify live Android interfaces. Descriptor + capabilities identify
 * reusable mappings only when the interface can be distinguished safely. */
final class GamepadIdentity {
    private static volatile int runtimeId=-1;
    static void forgetRuntime(){runtimeId=-1;}
    static String runtimeLabel(InputDevice d){
        return d.getName()+" • ID "+d.getId()+" / Kol "+d.getControllerNumber();
    }
    static String profile(InputDevice d){
        if(d==null)return "";
        TreeSet<String> axes=new TreeSet<>();
        for(InputDevice.MotionRange r:d.getMotionRanges())axes.add(r.getAxis()+"_"+r.getSource());
        StringBuilder b=new StringBuilder().append(d.getSources()).append('_').append(d.getKeyboardType()).append('_');
        for(String axis:axes)b.append(axis).append(',');
        int[] codes={KeyEvent.KEYCODE_BUTTON_A,KeyEvent.KEYCODE_BUTTON_B,KeyEvent.KEYCODE_BUTTON_X,KeyEvent.KEYCODE_BUTTON_Y,
            KeyEvent.KEYCODE_BUTTON_L1,KeyEvent.KEYCODE_BUTTON_R1,KeyEvent.KEYCODE_BUTTON_L2,KeyEvent.KEYCODE_BUTTON_R2,
            KeyEvent.KEYCODE_BUTTON_THUMBL,KeyEvent.KEYCODE_BUTTON_THUMBR,KeyEvent.KEYCODE_BUTTON_START,KeyEvent.KEYCODE_BUTTON_SELECT,
            KeyEvent.KEYCODE_DPAD_UP,KeyEvent.KEYCODE_DPAD_DOWN,KeyEvent.KEYCODE_DPAD_LEFT,KeyEvent.KEYCODE_DPAD_RIGHT,
            KeyEvent.KEYCODE_DPAD_CENTER,KeyEvent.KEYCODE_ENTER};
        try{for(boolean yes:d.hasKeys(codes))b.append(yes?'1':'0');}catch(RuntimeException ignored){b.append("unknown");}
        return b.toString();
    }
    static int descriptorCount(String desc){
        int n=0;
        for(int id:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(id);
            if(MapperService.allowedDevice(d)&&desc.equals(d.getDescriptor()))n++;
        }
        return n;
    }
    static boolean profileUnique(InputDevice d){
        if(!MapperService.allowedDevice(d))return false;
        String desc=d.getDescriptor(),tag=profile(d);int n=0;
        for(int id:InputDevice.getDeviceIds()){
            InputDevice other=InputDevice.getDevice(id);
            if(MapperService.allowedDevice(other)&&desc.equals(other.getDescriptor())&&tag.equals(profile(other)))n++;
        }
        return n==1;
    }
    static void noteAmbiguities(SharedPreferences p){
        HashMap<String,Integer> counts=new HashMap<>();
        for(int id:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(id);
            if(MapperService.allowedDevice(d))counts.put(d.getDescriptor(),counts.getOrDefault(d.getDescriptor(),0)+1);
        }
        SharedPreferences.Editor edit=null;
        for(Map.Entry<String,Integer> e:counts.entrySet())if(e.getValue()>1&&!p.getBoolean("ambiguous:"+e.getKey(),false)){
            if(edit==null)edit=p.edit();edit.putBoolean("ambiguous:"+e.getKey(),true);
        }
        if(edit!=null)edit.apply();
    }
    static InputDevice selected(SharedPreferences p){
        String desc=p.getString("device",""),tag=p.getString("profile","");
        if(desc.isEmpty())return null;
        InputDevice live=runtimeId<0?null:InputDevice.getDevice(runtimeId);
        if(MapperService.allowedDevice(live)&&desc.equals(live.getDescriptor())
            &&(!tag.isEmpty()?tag.equals(profile(live)):descriptorCount(desc)==1))return live;
        InputDevice result=null;
        for(int id:InputDevice.getDeviceIds()){
            InputDevice d=InputDevice.getDevice(id);
            if(!MapperService.allowedDevice(d)||!desc.equals(d.getDescriptor())||!tag.isEmpty()&&!tag.equals(profile(d)))continue;
            if(result!=null)return null; // two indistinguishable interfaces, no implicit runtime choice
            result=d;
        }
        if(result!=null){runtimeId=result.getId();return result;}
        return null;
    }
    static void select(SharedPreferences p,InputDevice d){
        noteAmbiguities(p);runtimeId=d.getId();
        p.edit().putString("device",d.getDescriptor()).putString("name",d.getName()).putString("profile",profile(d)).apply();
    }
    static boolean sameRuntime(InputDevice a,InputDevice b){
        return a!=null&&b!=null&&a.getId()==b.getId()&&a.getDescriptor().equals(b.getDescriptor())&&profile(a).equals(profile(b));
    }
    // 1.0.1 display correction: which on-screen button a physical key really is.
    static String labelKey(InputDevice d,String key){return "lbl:"+d.getDescriptor()+":"+key;}
    static int logical(SharedPreferences p,InputDevice d,String key,int keyCode){return d==null?keyCode:p.getInt(labelKey(d,key),keyCode);}
    static boolean corrected(SharedPreferences p,InputDevice d,String key){return d!=null&&p.contains(labelKey(d,key));}
    static String mapPrefix(InputDevice d){return "map2:"+d.getDescriptor()+":"+profile(d)+":";}
    static String legacyPrefix(InputDevice d){return "map:"+d.getDescriptor()+":";}
    static boolean legacySafe(SharedPreferences p,InputDevice d){
        if(descriptorCount(d.getDescriptor())>1){
            if(!p.getBoolean("ambiguous:"+d.getDescriptor(),false))p.edit().putBoolean("ambiguous:"+d.getDescriptor(),true).apply();
            return false;
        }
        return !p.getBoolean("ambiguous:"+d.getDescriptor(),false);
    }
    static int mappingAction(SharedPreferences p,InputDevice d,String key){
        boolean legacy=legacySafe(p,d);
        if(!profileUnique(d))return 0;
        String row=mapPrefix(d)+key;
        if(p.contains(row))return p.getInt(row,0);
        return legacy?p.getInt(legacyPrefix(d)+key,0):0;
    }
    static TreeMap<String,Integer> mappings(SharedPreferences p,InputDevice d){
        TreeMap<String,Integer> out=new TreeMap<>();
        if(!profileUnique(d))return out;
        String modern=mapPrefix(d),old=legacyPrefix(d);
        Map<String,?> all=p.getAll();
        if(legacySafe(p,d))for(Map.Entry<String,?> e:all.entrySet())
            if(e.getKey().startsWith(old)&&e.getValue() instanceof Integer)out.put(e.getKey().substring(old.length()),(Integer)e.getValue());
        for(Map.Entry<String,?> e:all.entrySet())
            if(e.getKey().startsWith(modern)&&e.getValue() instanceof Integer)out.put(e.getKey().substring(modern.length()),(Integer)e.getValue());
        return out;
    }
    static void clearMappings(SharedPreferences p,InputDevice d){
        if(!profileUnique(d))return;
        boolean legacy=legacySafe(p,d);String modern=mapPrefix(d),old=legacyPrefix(d);
        SharedPreferences.Editor e=p.edit();
        for(String key:p.getAll().keySet())if(key.startsWith(modern)||(legacy&&key.startsWith(old)))e.remove(key);
        e.putBoolean("enabled",false).apply();
    }
    static String axesLabel(InputDevice d){
        TreeSet<String> names=new TreeSet<>();
        for(InputDevice.MotionRange r:d.getMotionRanges())
            if((r.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK)names.add(MotionEvent.axisToString(r.getAxis()).replace("AXIS_",""));
        return names.isEmpty()?"Eksen yok":android.text.TextUtils.join("/",names);
    }
}
