package com.fatihkoc.controllerdiagnostics;
public final class T3SessionClockTest {
 static void yes(boolean x){if(!x)throw new AssertionError();}
 public static void main(String[] args){T3SessionClock c=new T3SessionClock();yes(!c.active(0));c.begin(1000);yes(c.active(1000)&&c.remain(1000)==1800000&&c.idle(1000)==-1);c.event(2000);yes(c.idle(4000)==2000);yes(c.active(1800999)&&c.remain(1800999)==1);yes(!c.active(1801000)&&c.remain(1801000)==0);c.event(1801000);yes(c.idle(1801000)==1799000);c.stop();yes(!c.active(1801000)&&c.idle(1801000)==-1);c.begin(2000000);yes(c.remain(2000000)==1800000);System.out.println("PASS monotonic 30-minute expiry, genuine event timing, stop/restart");}
}
