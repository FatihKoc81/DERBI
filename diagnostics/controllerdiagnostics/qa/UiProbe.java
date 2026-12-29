package com.fatihkoc.controllerdiagnostics.qaprobe;
import android.app.Instrumentation;
import android.app.UiAutomation;
import android.os.Bundle;
import android.graphics.Rect;
import android.view.accessibility.AccessibilityNodeInfo;
import android.view.accessibility.AccessibilityWindowInfo;
import android.accessibilityservice.AccessibilityServiceInfo;
import java.util.*;
import android.util.Xml;
import org.xmlpull.v1.XmlSerializer;
import java.io.StringWriter;

public class UiProbe extends Instrumentation {
    Bundle args;
    @Override public void onCreate(Bundle args){super.onCreate(args);this.args=args;start();}
    private AccessibilityNodeInfo find(AccessibilityNodeInfo n,String text,String id){
        if(n==null)return null;
        if((!id.isEmpty()&&id.equals(n.getViewIdResourceName()))||(!text.isEmpty()&&n.getText()!=null&&text.equals(n.getText().toString())))return AccessibilityNodeInfo.obtain(n);
        for(int i=0;i<n.getChildCount();i++){AccessibilityNodeInfo c=n.getChild(i);if(c==null)continue;AccessibilityNodeInfo f=find(c,text,id);c.recycle();if(f!=null)return f;}
        return null;
    }
    private boolean click(AccessibilityNodeInfo root,String text,String id){
        AccessibilityNodeInfo n=find(root,text,id);
        while(n!=null){if(n.isClickable()&&n.performAction(AccessibilityNodeInfo.ACTION_CLICK)){n.recycle();return true;}AccessibilityNodeInfo p=n.getParent();n.recycle();n=p;}
        return false;
    }
    private void node(XmlSerializer x, AccessibilityNodeInfo n)throws Exception{
        if(n==null)return;
        x.startTag(null,"node");
        Rect r=new Rect();n.getBoundsInScreen(r);
        x.attribute(null,"bounds",String.format("[%d,%d][%d,%d]",r.left,r.top,r.right,r.bottom));
        x.attribute(null,"text",n.getText()==null?"":n.getText().toString());
        x.attribute(null,"desc",n.getContentDescription()==null?"":n.getContentDescription().toString());
        x.attribute(null,"resource-id",n.getViewIdResourceName()==null?"":n.getViewIdResourceName());
        x.attribute(null,"focused",String.valueOf(n.isFocused()));
        x.attribute(null,"enabled",String.valueOf(n.isEnabled()));
        x.attribute(null,"package",n.getPackageName()==null?"":n.getPackageName().toString());
        for(int i=0;i<n.getChildCount();i++){AccessibilityNodeInfo c=n.getChild(i);if(c!=null){node(x,c);c.recycle();}}
        x.endTag(null,"node");
    }
    @Override public void onStart(){
        Bundle result=new Bundle();
        try{
            UiAutomation ua=getUiAutomation(UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES);
            AccessibilityServiceInfo info=ua.getServiceInfo();
            info.flags|=AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS;
            ua.setServiceInfo(info);
            ArrayList<AccessibilityNodeInfo> roots=new ArrayList<>();
            for(int i=0;i<20&&roots.isEmpty();i++){
                List<AccessibilityWindowInfo> ws=new ArrayList<>(ua.getWindows());
                ws.sort((a,b)->Integer.compare(b.getLayer(),a.getLayer()));
                for(AccessibilityWindowInfo w:ws){
                    if(w.getType()==AccessibilityWindowInfo.TYPE_APPLICATION){
                        AccessibilityNodeInfo n=w.getRoot();
                        if(n!=null)roots.add(n);
                    }
                    w.recycle();
                }
                if(roots.isEmpty()){
                    AccessibilityNodeInfo root=ua.getRootInActiveWindow();if(root!=null)roots.add(root);
                }
                if(roots.isEmpty())android.os.SystemClock.sleep(250);
            }
            if(roots.isEmpty())throw new IllegalStateException("No application window");
            String focus=args.getString("focusText","");
            if(!focus.isEmpty()){
                boolean focused=false;
                for(AccessibilityNodeInfo root:roots){AccessibilityNodeInfo n=find(root,focus,"");if(n!=null){focused=n.isFocused()||n.performAction(AccessibilityNodeInfo.ACTION_FOCUS);n.recycle();}root.recycle();}
                if(!focused)throw new IllegalStateException("Focus did not succeed");
                result.putString("focused","true");finish(-1,result);return;
            }
            String t=args.getString("clickText",""),id=args.getString("clickId","");
            if(!t.isEmpty()||!id.isEmpty()){
                boolean clicked=false;
                for(AccessibilityNodeInfo root:roots){if(!clicked)clicked=click(root,t,id);root.recycle();}
                if(!clicked)throw new IllegalStateException("Click did not succeed");result.putString("clicked","true");finish(-1,result);return;
            }
            StringWriter out=new StringWriter();
            XmlSerializer x=Xml.newSerializer();x.setOutput(out);x.startDocument("UTF-8",true);x.startTag(null,"root");
            for(AccessibilityNodeInfo root:roots){node(x,root);root.recycle();}x.endTag(null,"root");x.endDocument();
            result.putString("xml",android.util.Base64.encodeToString(out.toString().getBytes("UTF-8"),android.util.Base64.NO_WRAP));
            finish(-1,result);
        }catch(Exception e){result.putString("error",e.toString());finish(0,result);}
    }
}
