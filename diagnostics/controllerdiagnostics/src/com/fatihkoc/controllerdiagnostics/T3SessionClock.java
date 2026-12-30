package com.fatihkoc.controllerdiagnostics;
/** Monotonic 30-minute foreground diagnostic, no future scheduled background work. */
final class T3SessionClock {
    static final long LIMIT=30*60*1000L;
    private long start=-1,last=-1;
    void begin(long now){start=now;last=-1;}
    boolean active(long now){return start>=0 && now>=start && now-start<LIMIT;}
    long remain(long now){return active(now)?LIMIT-(now-start):0;}
    long idle(long now){return last<0?-1:Math.max(0,now-last);}
    long elapsed(long now){return start<0?0:Math.max(0,Math.min(LIMIT,now-start));}
    void event(long now){if(active(now))last=now;}
    void stop(){start=-1;last=-1;}
}
