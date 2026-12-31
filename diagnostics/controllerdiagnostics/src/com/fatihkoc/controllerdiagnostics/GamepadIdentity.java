package com.fatihkoc.controllerdiagnostics;
import android.view.InputDevice;
import android.view.MotionEvent;
import java.util.*;
final class GamepadIdentity {
    private static int runtimeId=-1;
    private static String descriptor="";
    static String runtimeLabel(InputDevice d){return d.getName()+" • ID "+d.getId()+" / Kol "+d.getControllerNumber();}
    static void select(InputDevice d){if(DiagnosticDevices.allowedDevice(d)){if(ShortcutGuardService.ready()&&runtimeId!=d.getId())ShortcutGuardService.instance.reset();runtimeId=d.getId();descriptor=d.getDescriptor();}}
    static void clear(){runtimeId=-1;descriptor="";}
    static InputDevice selected(){InputDevice d=InputDevice.getDevice(runtimeId);if(!DiagnosticDevices.allowedDevice(d)||!descriptor.equals(d.getDescriptor())){clear();return null;}return d;}
    static ArrayList<InputDevice> connected(){
        ArrayList<InputDevice> list=new ArrayList<>();
        for(int id:InputDevice.getDeviceIds()){InputDevice d=InputDevice.getDevice(id);if(DiagnosticDevices.allowedDevice(d))list.add(d);}
        list.sort((a,b)->Integer.compare(a.getId(),b.getId()));return list;
    }
    static String axesLabel(InputDevice d){
        TreeSet<String> names=new TreeSet<>();
        for(InputDevice.MotionRange r:d.getMotionRanges())if((r.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK)names.add(MotionEvent.axisToString(r.getAxis()).replace("AXIS_",""));
        return names.isEmpty()?"Eksen yok":android.text.TextUtils.join("/",names);
    }
}
