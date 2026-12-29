package com.fatihkoc.controllerdiagnostics;
import java.util.*;

/** Strict, fail-closed input descriptor parser for ordinary gamepad/joystick HID.
 * No guessed byte layouts, no keyboard/consumer/system controls, no raw byte display. */
final class UsbGamepadReport {
    static final int VID=0x0810, PID=0x023b, MAX_DESCRIPTOR=4096, MAX_BITS=1024;
    static boolean receiver(int vid,int pid){return vid==VID&&pid==PID;}
    static boolean interfaceShape(int klass,int subclass,int protocol,int alternate,int interruptInputs){
        return klass==3&&subclass==0&&protocol==0&&alternate==0&&interruptInputs==1;
    }
    static class Field {
        final int bit,size,page,usage; final boolean signed;
        Field(int bit,int size,int page,int usage,boolean signed){this.bit=bit;this.size=size;this.page=page;this.usage=usage;this.signed=signed;}
        String name(){if(page==9)return "Düğme "+usage;
            switch(usage){case 0x30:return "X";case 0x31:return "Y";case 0x32:return "Z";case 0x33:return "Rx";case 0x34:return "Ry";case 0x35:return "Rz";case 0x36:return "Sürgü";case 0x37:return "Kadran";case 0x38:return "Tekerlek";case 0x39:return "Yön (Hat)";default:throw new IllegalArgumentException("Eksen");}}
    }
    static class Format {
        int bits; final ArrayList<Field> fields=new ArrayList<>();
    }
    static class Layout {
        final TreeMap<Integer,Format> formats;final boolean withIds;
        Layout(TreeMap<Integer,Format> f, boolean ids){formats=f;withIds=ids;}
        int maxBytes(){int m=0;for(Format f:formats.values())m=Math.max(m,(f.bits+7)/8+(withIds?1:0));return m;}
        Map<String,Integer> decode(byte[] report,int len){
            if(report==null||len<=0||len>report.length)return null;
            int id=withIds?report[0]&255:0;Format f=formats.get(id);int offset=withIds?1:0;
            if(f==null||len!=offset+(f.bits+7)/8)return null;
            LinkedHashMap<String,Integer> out=new LinkedHashMap<>();
            for(Field x:f.fields){int v=0;for(int i=0;i<x.size;i++){int bit=x.bit+i;v|=((report[offset+bit/8]>>(bit%8))&1)<<i;}
                if(x.signed&&(v&(1<<(x.size-1)))!=0)v|=(-1<<x.size);
                out.put("R"+id+" • "+x.name(),v);
            }return out;
        }
    }
    static int lengthForInterface(byte[] raw,int interfaceId){
        if(raw==null)return -1;
        int length=-1;boolean target=false;
        for(int p=0;p<raw.length;){
            if(p+2>raw.length)return -1;int n=raw[p]&255,type=raw[p+1]&255;
            if(n<2||p+n>raw.length)return -1;
            if(type==2)target=false;
            else if(type==4){if(n<9)return -1;target=(raw[p+2]&255)==interfaceId&&(raw[p+3]&255)==0&&(raw[p+5]&255)==3&&(raw[p+6]&255)==0&&(raw[p+7]&255)==0;}
            else if(type==0x21&&target){
                if(n<6)return -1;int count=raw[p+5]&255;
                if(6+3*count>n)return -1;
                for(int k=0;k<count;k++){int q=p+6+k*3;if((raw[q]&255)==0x22){
                    int v=(raw[q+1]&255)|((raw[q+2]&255)<<8);
                    if(length>=0||v<1||v>MAX_DESCRIPTOR)return -1;length=v;
                }}
            }p+=n;
        }return length;
    }
    static Layout parse(byte[] desc){
        if(desc==null||desc.length<1||desc.length>MAX_DESCRIPTOR)throw invalid();
        int page=0,size=0,count=0,id=0,min=0,depth=0;boolean ids=false,hasApp=false;
        ArrayList<Integer> usage=new ArrayList<>();Integer lo=null,hi=null;
        TreeMap<Integer,Format> formats=new TreeMap<>();
        for(int p=0;p<desc.length;){
            int b=desc[p++]&255;if(b==0xfe)throw invalid();
            int n=b&3;if(n==3)n=4;if(p+n>desc.length)throw invalid();
            long raw=0;for(int j=0;j<n;j++)raw|=(long)(desc[p++]&255)<<(8*j);
            int u=(int)raw;int s=(int)raw;
            if(n>0&&n<4&&(raw&(1L<<(n*8-1)))!=0)s|=(-1<<(n*8));
            int type=(b>>2)&3,tag=(b>>4)&15;
            if(type==1){
                switch(tag){
                    case 0:if(u!=1&&u!=9)throw invalid();page=u;break;
                    case 1:min=s;break;
                    case 2:case 3:case 4:case 5:case 6:break;
                    case 7:if(u<1||u>16)throw invalid();size=u;break;
                    case 8:if(u<1||u>255||formats.containsKey(0))throw invalid();id=u;ids=true;break;
                    case 9:if(u<1||u>128)throw invalid();count=u;break;
                    default:throw invalid(); // push/pop, reserved, vendor, long items not permitted
                }
            }else if(type==2){
                // No embedded 32-bit usage pages, delimiter alternatives, or unknown local syntax.
                if(n>2)throw invalid();
                if(tag==0){if(usage.size()>=128)throw invalid();usage.add(u);}
                else if(tag==1)lo=u;else if(tag==2)hi=u;
                else if(tag==3||tag==4||tag==5||tag==7||tag==8||tag==9){/* designator/string indices are not input */}
                else throw invalid();
            }else if(type==0){
                if(tag==10){ // Collection
                    if(depth==0){if(u!=1||page!=1||usage.size()!=1||(usage.get(0)!=4&&usage.get(0)!=5)||lo!=null||hi!=null)throw invalid();hasApp=true;}
                    else if(u!=0&&u!=2)throw invalid(); // only physical/logical subcollections
                    depth++;if(depth>8)throw invalid();
                }else if(tag==12){if(depth<=0||n!=0)throw invalid();depth--;}
                else if(tag==8){
                    if(depth<=0||!hasApp||size<1||count<1||ids&&id==0)throw invalid();
                    Format f=formats.get(id);if(f==null){f=new Format();formats.put(id,f);}
                    if(f.bits+size*count>MAX_BITS)throw invalid();
                    boolean constant=(u&1)!=0,variable=(u&2)!=0,relative=(u&4)!=0;
                    if(!constant){
                        if(!variable||relative)throw invalid();
                        ArrayList<Integer> values=new ArrayList<>(usage);
                        if(lo!=null||hi!=null){if(lo==null||hi==null||lo<0||hi<lo||hi-lo>=128)throw invalid();for(int v=lo;v<=hi;v++)values.add(v);}
                        if(values.size()!=count)throw invalid(); // no implicit repeats/guessing
                        for(int k=0;k<count;k++){
                            int v=values.get(k);boolean button=page==9&&v>=1&&v<=128&&size==1&&min>=0;
                            boolean axis=page==1&&v>=0x30&&v<=0x39;
                            if(!button&&!axis)throw invalid();
                            for(Field old:f.fields)if(old.page==page&&old.usage==v)throw invalid();
                            f.fields.add(new Field(f.bits+k*size,size,page,v,min<0));
                        }
                    }f.bits+=size*count;
                }else throw invalid(); // output, feature and unrecognized main items rejected
                usage.clear();lo=null;hi=null;
            }else throw invalid();
        }
        if(depth!=0||!hasApp||formats.isEmpty())throw invalid();
        for(Format f:formats.values())if(f.bits<=0||f.fields.isEmpty())throw invalid();
        return new Layout(formats,ids);
    }
    static IllegalArgumentException invalid(){return new IllegalArgumentException("Saf oyun kolu HID tanımı doğrulanamadı.");}
}
