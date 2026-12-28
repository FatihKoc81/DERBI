package com.fatihkoc.kolmapper.qaprobe;
import android.app.Instrumentation;
import android.app.UiAutomation;
import android.os.Bundle;
import android.graphics.Rect;
import android.view.accessibility.AccessibilityNodeInfo;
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
        x.attribute(null,"resource-id",n.getViewIdResourceName()==null?"":n.getViewIdResourceName());
        x.attribute(null,"package",n.getPackageName()==null?"":n.getPackageName().toString());
        for(int i=0;i<n.getChildCount();i++){AccessibilityNodeInfo c=n.getChild(i);if(c!=null){node(x,c);c.recycle();}}
        x.endTag(null,"node");
    }
    @Override public void onStart(){
        Bundle result=new Bundle();
        try{
            UiAutomation ua=getUiAutomation(UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES);
            AccessibilityNodeInfo root=null;
            for(int i=0;i<20 && root==null;i++){root=ua.getRootInActiveWindow();if(root==null)android.os.SystemClock.sleep(250);}
            if(root==null)throw new IllegalStateException("No active window");
            String t=args.getString("clickText",""),id=args.getString("clickId","");
            if(!t.isEmpty()||!id.isEmpty()){
                if(!click(root,t,id))throw new IllegalStateException("Click did not succeed");
                root.recycle();result.putString("clicked","true");finish(-1,result);return;
            }
            StringWriter out=new StringWriter();
            XmlSerializer x=Xml.newSerializer();x.setOutput(out);x.startDocument("UTF-8",true);x.startTag(null,"root");
            node(x,root);x.endTag(null,"root");x.endDocument();root.recycle();
            result.putString("xml",android.util.Base64.encodeToString(out.toString().getBytes("UTF-8"),android.util.Base64.NO_WRAP));
            finish(-1,result);
        }catch(Exception e){result.putString("error",e.toString());finish(0,result);}
    }
}
