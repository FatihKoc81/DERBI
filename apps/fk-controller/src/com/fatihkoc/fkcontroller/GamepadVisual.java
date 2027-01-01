package com.fatihkoc.fkcontroller;
import android.content.Context;
import android.graphics.*;
import android.view.*;
import java.util.*;

/** Pure foreground visualizer: colors only actual Android events, never guesses
 * a proprietary physical button from ENTER, a generic button number or OEM key. */
final class GamepadVisual extends View {
    static final int BG=0xff10171e, BODY=0xff273743, EDGE=0xff78919e, ACTIVE=0xff37ead2, NORMAL=0xff13212b, WHITE=0xffedf4f6;
    static final LinkedHashMap<Integer,String> BUTTONS=new LinkedHashMap<>();
    static {
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_A,"A");BUTTONS.put(KeyEvent.KEYCODE_BUTTON_B,"B");
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_X,"X");BUTTONS.put(KeyEvent.KEYCODE_BUTTON_Y,"Y");
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_L1,"L1");BUTTONS.put(KeyEvent.KEYCODE_BUTTON_R1,"R1");
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_L2,"L2");BUTTONS.put(KeyEvent.KEYCODE_BUTTON_R2,"R2");
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_THUMBL,"L3");BUTTONS.put(KeyEvent.KEYCODE_BUTTON_THUMBR,"R3");
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_SELECT,"SELECT");BUTTONS.put(KeyEvent.KEYCODE_BUTTON_START,"START");
        BUTTONS.put(KeyEvent.KEYCODE_DPAD_UP,"Yön yukarı");BUTTONS.put(KeyEvent.KEYCODE_DPAD_DOWN,"Yön aşağı");
        BUTTONS.put(KeyEvent.KEYCODE_DPAD_LEFT,"Yön sol");BUTTONS.put(KeyEvent.KEYCODE_DPAD_RIGHT,"Yön sağ");
        BUTTONS.put(KeyEvent.KEYCODE_BUTTON_MODE,"MODE");
    }
    final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
    final HashSet<Integer> pressed=new HashSet<>();
    final HashMap<Integer,Float> axes=new HashMap<>();
    InputDevice device;
    boolean leftReported,rightReported,alternateRight,hasHat,hasLTrigger,hasRTrigger;
    GamepadVisual(Context c){super(c);setFocusable(false);setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);update();}
    void choose(InputDevice d){
        if(device!=null&&d!=null&&device.getId()==d.getId())return;
        device=d;pressed.clear();axes.clear();
        leftReported=range(MotionEvent.AXIS_X)&&range(MotionEvent.AXIS_Y);
        rightReported=range(MotionEvent.AXIS_Z)&&range(MotionEvent.AXIS_RZ);
        alternateRight=range(MotionEvent.AXIS_RX)&&range(MotionEvent.AXIS_RY);
        hasHat=range(MotionEvent.AXIS_HAT_X)||range(MotionEvent.AXIS_HAT_Y);
        hasLTrigger=range(MotionEvent.AXIS_LTRIGGER)||range(MotionEvent.AXIS_BRAKE);
        hasRTrigger=range(MotionEvent.AXIS_RTRIGGER)||range(MotionEvent.AXIS_GAS);
        update();
    }
    boolean range(int axis){return device!=null&&device.getMotionRange(axis,InputDevice.SOURCE_JOYSTICK)!=null;}
    float value(int axis){Float x=axes.get(axis);return x==null?0:x;}
    float center(int axis){
        InputDevice.MotionRange r=device==null?null:device.getMotionRange(axis,InputDevice.SOURCE_JOYSTICK);
        if(r==null||!axes.containsKey(axis))return 0;
        float v=value(axis),flat=Math.max(0,r.getFlat());
        if(Math.abs(v)<=flat)return 0;
        float scale=v<0?Math.abs(r.getMin()):Math.abs(r.getMax());
        return scale<=0?0:Math.max(-1,Math.min(1,v/scale));
    }
    float trigger(int axis){
        InputDevice.MotionRange r=device==null?null:device.getMotionRange(axis,InputDevice.SOURCE_JOYSTICK);
        if(r==null||!axes.containsKey(axis)||r.getMax()==r.getMin())return 0;
        return Math.max(0,Math.min(1,(value(axis)-r.getMin())/(r.getMax()-r.getMin())));
    }
    void key(KeyEvent e){
        choose(e.getDevice());
        if(e.getAction()==KeyEvent.ACTION_DOWN)pressed.add(e.getKeyCode());
        else if(e.getAction()==KeyEvent.ACTION_UP)pressed.remove(e.getKeyCode());
        update();
    }
    void press(InputDevice d,int code,boolean isDown){
        choose(d);
        if(isDown)pressed.add(code);else pressed.remove(code);
        update();
    }
    void motion(MotionEvent e){
        choose(e.getDevice());
        if(device!=null)for(InputDevice.MotionRange r:device.getMotionRanges())
            if((r.getSource()&InputDevice.SOURCE_JOYSTICK)==InputDevice.SOURCE_JOYSTICK)
                axes.put(r.getAxis(),e.getAxisValue(r.getAxis()));
        update();
    }
    boolean down(int code){return pressed.contains(code);}
    boolean other(){for(int key:pressed)if(!BUTTONS.containsKey(key))return true;return false;}
    String labelFor(int code){String n=BUTTONS.get(code);return n==null?"Android / diğer giriş":n;}
    boolean left(){return down(KeyEvent.KEYCODE_DPAD_LEFT)||center(MotionEvent.AXIS_HAT_X)<-.5f;}
    boolean right(){return down(KeyEvent.KEYCODE_DPAD_RIGHT)||center(MotionEvent.AXIS_HAT_X)>.5f;}
    boolean up(){return down(KeyEvent.KEYCODE_DPAD_UP)||center(MotionEvent.AXIS_HAT_Y)<-.5f;}
    boolean bottom(){return down(KeyEvent.KEYCODE_DPAD_DOWN)||center(MotionEvent.AXIS_HAT_Y)>.5f;}
    boolean l2(){return down(KeyEvent.KEYCODE_BUTTON_L2)||Math.max(trigger(MotionEvent.AXIS_LTRIGGER),trigger(MotionEvent.AXIS_BRAKE))>.08f;}
    boolean r2(){return down(KeyEvent.KEYCODE_BUTTON_R2)||Math.max(trigger(MotionEvent.AXIS_RTRIGGER),trigger(MotionEvent.AXIS_GAS))>.08f;}
    void update(){
        ArrayList<String> active=new ArrayList<>();
        for(Map.Entry<Integer,String> b:BUTTONS.entrySet())if(down(b.getKey()))active.add(b.getValue());
        if(left()&&!active.contains("Yön sol"))active.add("Yön sol");
        if(right()&&!active.contains("Yön sağ"))active.add("Yön sağ");
        if(up()&&!active.contains("Yön yukarı"))active.add("Yön yukarı");
        if(bottom()&&!active.contains("Yön aşağı"))active.add("Yön aşağı");
        if(l2()&&!active.contains("L2"))active.add("L2");if(r2()&&!active.contains("R2"))active.add("R2");
        if(leftReported&&(Math.abs(center(MotionEvent.AXIS_X))>.08f||Math.abs(center(MotionEvent.AXIS_Y))>.08f))active.add("Sol analog X/Y (Android ekseni)");
        if(rightReported&&(Math.abs(center(MotionEvent.AXIS_Z))>.08f||Math.abs(center(MotionEvent.AXIS_RZ))>.08f))active.add("Sağ analog Z/RZ");
        if(alternateRight&&(Math.abs(center(MotionEvent.AXIS_RX))>.08f||Math.abs(center(MotionEvent.AXIS_RY))>.08f))active.add("Sağ alternatif RX/RY");
        if(other())active.add("Android / diğer giriş");
        setContentDescription("Gamepad görsel testi • "+(device==null?"Giriş bekleniyor":"ID "+device.getId())+" • Aktif: "+(active.isEmpty()?"Yok":android.text.TextUtils.join(", ",active)));
        invalidate();
    }
    void box(Canvas c,float l,float t,float r,float b,float rad,boolean lit,String text){
        p.setStyle(Paint.Style.FILL);p.setColor(lit?ACTIVE:NORMAL);c.drawRoundRect(l,t,r,b,rad,rad,p);
        p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(3);p.setColor(lit?ACTIVE:EDGE);c.drawRoundRect(l,t,r,b,rad,rad,p);
        p.setStyle(Paint.Style.FILL);txt(c,text,(l+r)/2,(t+b)/2+6,17,lit?BG:WHITE);
    }
    void circ(Canvas c,float x,float y,float r,boolean lit,String s){
        p.setStyle(Paint.Style.FILL);p.setColor(lit?ACTIVE:NORMAL);c.drawCircle(x,y,r,p);
        p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(3);p.setColor(lit?ACTIVE:EDGE);c.drawCircle(x,y,r,p);p.setStyle(Paint.Style.FILL);txt(c,s,x,y+7,22,lit?BG:WHITE);
    }
    void txt(Canvas c,String s,float x,float y,float size,int color){
        p.setColor(color);p.setTextAlign(Paint.Align.CENTER);p.setTypeface(Typeface.create("sans-serif",Typeface.BOLD));p.setTextSize(size);c.drawText(s,x,y,p);
    }
    void stick(Canvas c,float x,float y,boolean available,boolean clicked,float dx,float dy,String name){
        p.setStyle(Paint.Style.FILL);p.setColor(NORMAL);c.drawCircle(x,y,69,p);
        p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(clicked?7:3);p.setColor(clicked?ACTIVE:EDGE);c.drawCircle(x,y,69,p);
        p.setStyle(Paint.Style.FILL);p.setColor(available?((Math.abs(dx)>.08||Math.abs(dy)>.08||clicked)?ACTIVE:EDGE):0xff3d4b54);c.drawCircle(x+dx*38,y+dy*38,25,p);
        txt(c,name,x,y+97,17,WHITE);
    }
    @Override protected void onDraw(Canvas c){
        super.onDraw(c);c.drawColor(BG);float scale=Math.min(getWidth()/1000f,getHeight()/520f);
        if(scale<=0)return;c.save();c.translate((getWidth()-1000*scale)/2,(getHeight()-520*scale)/2);c.scale(scale,scale);
        Path shell=new Path();shell.moveTo(220,105);shell.cubicTo(150,105,119,151,102,226);
        shell.lineTo(60,389);shell.cubicTo(43,455,90,492,140,467);shell.cubicTo(191,441,224,395,272,383);
        shell.cubicTo(332,363,668,363,728,383);shell.cubicTo(776,395,809,441,860,467);shell.cubicTo(910,492,957,455,940,389);
        shell.lineTo(898,226);shell.cubicTo(881,151,850,105,780,105);shell.close();
        p.setStyle(Paint.Style.FILL);p.setColor(BODY);c.drawPath(shell,p);p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(4);p.setColor(EDGE);c.drawPath(shell,p);p.setStyle(Paint.Style.FILL);
        box(c,160,36,326,68,12,l2(),"L2");box(c,674,36,840,68,12,r2(),"R2");
        box(c,150,76,336,110,12,down(KeyEvent.KEYCODE_BUTTON_L1),"L1");box(c,664,76,850,110,12,down(KeyEvent.KEYCODE_BUTTON_R1),"R1");
        box(c,188,165,236,219,8,up(),"▲");box(c,188,267,236,321,8,bottom(),"▼");
        box(c,139,216,188,268,8,left(),"◀");box(c,236,216,285,268,8,right(),"▶");
        box(c,188,216,236,268,7,false,"");
        circ(c,780,300,34,down(KeyEvent.KEYCODE_BUTTON_A),"A");
        circ(c,835,245,34,down(KeyEvent.KEYCODE_BUTTON_B),"B");
        circ(c,725,245,34,down(KeyEvent.KEYCODE_BUTTON_X),"X");
        circ(c,780,190,34,down(KeyEvent.KEYCODE_BUTTON_Y),"Y");
        box(c,360,150,460,182,12,down(KeyEvent.KEYCODE_BUTTON_SELECT),"SELECT");
        box(c,540,150,640,182,12,down(KeyEvent.KEYCODE_BUTTON_START),"START");
        circ(c,500,214,27,down(KeyEvent.KEYCODE_BUTTON_MODE),"M");
        stick(c,375,330,leftReported,down(KeyEvent.KEYCODE_BUTTON_THUMBL),center(MotionEvent.AXIS_X),center(MotionEvent.AXIS_Y),"SOL / L3");
        boolean altActive=alternateRight&&(!rightReported||Math.abs(center(MotionEvent.AXIS_RX))>.08f||Math.abs(center(MotionEvent.AXIS_RY))>.08f);
        stick(c,625,330,rightReported||alternateRight,down(KeyEvent.KEYCODE_BUTTON_THUMBR),center(altActive?MotionEvent.AXIS_RX:MotionEvent.AXIS_Z),center(altActive?MotionEvent.AXIS_RY:MotionEvent.AXIS_RZ),altActive?"SAĞ RX/RY":"SAĞ Z/RZ");
        box(c,405,452,595,490,12,other(),"DİĞER KOD");
        c.restore();
    }
}
