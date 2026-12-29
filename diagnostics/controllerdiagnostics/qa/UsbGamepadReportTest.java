package com.fatihkoc.controllerdiagnostics;
import java.util.*;
public class UsbGamepadReportTest {
    static byte[] b(int... v){byte[] r=new byte[v.length];for(int i=0;i<v.length;i++)r[i]=(byte)v[i];return r;}
    static void check(boolean ok,String why){if(!ok)throw new AssertionError(why);}
    static void reject(byte[] d){try{UsbGamepadReport.parse(d);throw new AssertionError("Unsafe descriptor accepted");}catch(IllegalArgumentException expected){}}
    public static void main(String[] args){
        byte[] descriptor=b(5,1,9,5,0xa1,1, // joystick application
            0x85,1,5,9,0x19,1,0x29,16,0x15,0,0x25,1,0x75,1,0x95,16,0x81,2,
            0x85,2,5,1,9,0x33,9,0x34,0x15,0x81,0x25,0x7f,0x75,8,0x95,2,0x81,2,0xc0);
        UsbGamepadReport.Layout l=UsbGamepadReport.parse(descriptor);
        Map<String,Integer> x=l.decode(b(1,4,0),3), analog=l.decode(b(2,0x81,0),3);
        check(x.get("R1 • Düğme 3")==1,"button field");
        check(analog.get("R2 • Rx")==-127,"right analog left field");
        check(!x.equals(analog),"distinct reports disambiguated even if Android emits same key");
        check(x.equals(l.decode(b(1,4,0),3)),"identical USB reports not distinguishable");
        check(l.decode(b(3,0,0),3)==null,"unknown ID");
        check(l.decode(b(1,4),2)==null,"short report");
        check(l.decode(b(1,4,0,0),4)==null,"oversized report");
        check(l.maxBytes()==3,"bounded max");
        reject(b(5,1,9,6,0xa1,1,0xc0)); // keyboard
        reject(b(5,0x0c,9,1,0xa1,1,0xc0)); // consumer
        reject(b(5,1,9,0x80,0xa1,1,0xc0)); // system
        reject(b(5,1,9,5,0xa1,1,0x75,8,0x95,1,0x09,0x81,0x81,2,0xc0)); // system usage
        reject(b(5,1,9,5,0xa1,1,0x75,1,0x95,1,5,9,9,1,0x91,2,0xc0)); // output
        reject(Arrays.copyOf(descriptor,descriptor.length-1));
        byte[] config=b(9,2,27,0,1,1,0,128,50,9,4,2,0,1,3,0,0,0,9,0x21,0x11,1,0,1,0x22,descriptor.length,0);
        check(UsbGamepadReport.lengthForInterface(config,2)==descriptor.length,"descriptor interface");
        check(UsbGamepadReport.lengthForInterface(config,1)==-1,"wrong interface");
        check(UsbGamepadReport.receiver(2064,571)&&!UsbGamepadReport.receiver(2064,572),"receiver exact");
        check(UsbGamepadReport.interfaceShape(3,0,0,0,1)&&!UsbGamepadReport.interfaceShape(3,1,1,0,1),"shape reject keyboard");
        System.out.println("PASS exact receiver gate, HID descriptor reject, split reports, signed axis, identical report ambiguity and bounds.");
    }
}
