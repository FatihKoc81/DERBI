package com.fatihkoc.controllerdiagnostics;
import android.view.InputDevice;
import android.view.KeyEvent;
final class DiagnosticDevices {
    static String describe(KeyEvent e){
        InputDevice d=e.getDevice();
        return (d==null?"":GamepadIdentity.runtimeLabel(d)+" • ")+"Kod: "+e.getScanCode()+"   Android: "+e.getKeyCode()+" ("+KeyEvent.keyCodeToString(e.getKeyCode())+") • Kaynak 0x"+Integer.toHexString(e.getSource());
    }
    static boolean receiverName(String raw){
        String n=raw==null?"":raw.toLowerCase(java.util.Locale.ROOT).replaceAll("[\\s_-]+"," ").trim();
        return n.equals("bt rc833a b1")||n.startsWith("bt rc833a b1 ")||n.contains("ir receiver")||n.contains("infrared receiver")||n.contains("ir remote")||n.contains("infrared remote")||n.contains("virtual search")||n.equals("virtual")||n.startsWith("virtual ");
    }
    static boolean physical(InputDevice d){return d!=null&&!d.isVirtual()&&d.getId()>=0;}
    // Real controller capability, not merely a physical Android input device.
    // An IR TV receiver, ordinary keyboard or D-pad-only remote is not safe to remap.
    static boolean allowedDevice(InputDevice d){
        if(!physical(d)||receiverName(d.getName()))return false;
        if(d.supportsSource(InputDevice.SOURCE_GAMEPAD)||d.supportsSource(InputDevice.SOURCE_JOYSTICK))return true;
        try {
            boolean[] gameKeys=d.hasKeys(KeyEvent.KEYCODE_BUTTON_A,KeyEvent.KEYCODE_BUTTON_B,KeyEvent.KEYCODE_BUTTON_X,KeyEvent.KEYCODE_BUTTON_Y,
                KeyEvent.KEYCODE_BUTTON_L1,KeyEvent.KEYCODE_BUTTON_R1,KeyEvent.KEYCODE_BUTTON_START,KeyEvent.KEYCODE_BUTTON_SELECT);
            int n=0;for(boolean yes:gameKeys)if(yes)n++;
            return n>=2;
        }catch(RuntimeException ignored){return false;}
    }
    static String capabilities(InputDevice d){
        if(d.supportsSource(InputDevice.SOURCE_GAMEPAD)&&d.supportsSource(InputDevice.SOURCE_JOYSTICK))return "Gamepad + joystick";
        if(d.supportsSource(InputDevice.SOURCE_GAMEPAD))return "Gamepad";
        if(d.supportsSource(InputDevice.SOURCE_JOYSTICK))return "Joystick";
        return "Oyun tuşları";
    }

}
