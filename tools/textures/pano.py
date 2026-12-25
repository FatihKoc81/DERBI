"""Reklam panoları ve LED şerit atlası (3.34). Bütün adlar ve çizimler kurgusaldır. python3 pano.py [çıkış]
2048×1024, 8 sıra (her sıra 14 m × 0.95 m): 0-4 saha kenarı panosu, 5-7 tribün önü LED şeridi."""
import sys,os,math,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
OUT=sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../native/assets/saha')
F='/usr/share/fonts/opentype/inter/InterDisplay-'
W,H,S=2048,128,2
def fnt(k,s): return ImageFont.truetype(F+k+'.otf',int(s*S))
def grad(w,h,*c):
    c=np.array(c,float); t=np.linspace(0,len(c)-1,w); i=np.minimum(t.astype(int),len(c)-2); f=(t-i)[:,None]; r=c[i]*(1-f)+c[i+1]*f
    return Image.fromarray(np.broadcast_to(r[None],(h,w,3)).astype(np.uint8))
def txt(d,x,y,s,f,c,anc='lm'): d.text((x*S,y*S),s,font=f,fill=c,anchor=anc)
def poly(d,p,c): d.polygon([(x*S,y*S) for x,y in p],fill=c)
def panel(w,ad,alt,bg,resim,yazi=(255,255,255),ikinci=None):
    im=grad(w*S,H*S,*bg); d=ImageDraw.Draw(im,'RGBA'); resim(d,w); f=fnt('BlackItalic',62); b=d.textlength(ad,font=f)/S
    if b>w*.56: f=fnt('BlackItalic',62*w*.56/b)
    txt(d,40,52,ad,f,yazi); txt(d,42,99,alt,fnt('SemiBold',25),ikinci or yazi); return im
def dag(c1,c2,gunes):
    def r(d,w):
        x0=w*.56; d.ellipse([(w*.8-38)*S,20*S,(w*.8+38)*S,96*S],fill=gunes)
        poly(d,[(x0,128),(x0+90,58),(x0+140,92),(x0+230,30),(x0+330,100),(x0+390,66),(w,110),(w,128)],c1)
        poly(d,[(x0-30,128),(x0+60,96),(x0+170,112),(x0+260,84),(w,122),(w,128)],c2)
    return r
def dalga(c):
    def r(d,w):
        for k in range(5):
            p=[(x,70+k*13+math.sin(x*.021+k*.9)*16) for x in range(int(w*.63),w+8,6)]
            d.line([(a*S,b*S) for a,b in p],fill=c+(230-k*34,),width=int((9-k)*S))
    return r
def serit(c,n=6):
    def r(d,w):
        for k in range(n): x=w*.6+k*62; poly(d,[(x,128),(x+34,128),(x+98,0),(x+64,0)],c+(int(255*(.35+.65*k/n)),))
    return r
def top(c,z):
    def r(d,w):
        cx,cy,R=w*.8,70,86; d.ellipse([(cx-R)*S,(cy-R)*S,(cx+R)*S,(cy+R)*S],fill=c)
        for k in range(5):
            a=k*math.tau/5-.6; q=[(cx+math.cos(a)*R*.62+math.cos(a+j*math.tau/5)*20,cy+math.sin(a)*R*.62+math.sin(a+j*math.tau/5)*20) for j in range(5)]; poly(d,q,z)
        poly(d,[(cx+math.cos(j*math.tau/5+.3)*24,cy+math.sin(j*math.tau/5+.3)*24) for j in range(5)],z)
    return r
def bina(c):
    def r(d,w):
        x=w*.56
        for k,h in enumerate([50,84,62,100,74,92,56,80,66]):
            d.rectangle([x*S,(128-h)*S,(x+42)*S,128*S],fill=c+(150+k%3*40,))
            for yy in range(int(128-h)+10,124,16):
                for xx in (8,24): d.rectangle([(x+xx)*S,yy*S,(x+xx+8)*S,(yy+7)*S],fill=(255,225,140,210))
            x+=48
    return r
A=1024
SIRA=[(panel(A,'POYRAZ','Yolların yeni sahibi',[(196,120,70),(233,170,112),(120,130,160)],dag((92,78,92),(58,50,64),(255,224,170))),
       panel(A,'KARTAL OTOMOTİV','Şimdi keşfet',[(24,28,38),(60,66,82),(148,152,164)],serit((236,238,244)))),
      (panel(A,'MAVİ HAVAYOLLARI','Her deplasmana birlikte',[(8,58,140),(20,120,214),(150,212,246)],dalga((255,255,255))),
       panel(A,'GÜNEŞ İÇECEK','Buz gibi, tam zamanında',[(230,88,20),(250,150,30),(255,214,90)],dag((206,60,24),(160,36,20),(255,246,200)))),
      (panel(A,'ÇINAR BANKASI','Yanındayız',[(6,74,60),(12,122,92),(120,196,140)],bina((4,52,44))),
       panel(A,'YILDIZ SPOR','Formanı giy, sahaya gel',[(28,20,70),(74,34,140),(208,64,150)],top((250,250,252),(40,24,80)))),
      (panel(A,'BOĞAZ TELEKOM','Kesintisiz bağlan',[(120,8,40),(200,20,52),(248,110,80)],dalga((255,232,200))),
       panel(A,'ANADOLU ENERJİ','Gücün kaynağı',[(16,34,60),(24,84,120),(250,190,60)],serit((255,206,84)))),
      (panel(A,'TURKUAZ SİGORTA','Gözün arkada kalmasın',[(0,92,104),(0,150,160),(170,232,220)],dag((0,86,98),(0,58,72),(255,250,220))),
       panel(A,'ATLAS KARGO','Yarın kapında',[(44,44,48),(90,84,70),(250,200,40)],serit((255,214,50))))]
def led(zemin,renk,soz,alt):
    im=Image.new('RGB',(W*S,H*S),zemin); d=ImageDraw.Draw(im,'RGBA')
    for k in range(4):
        x=k*512
        # DERBİ işareti: eğik iki kanat (kendi çizimimiz)
        poly(d,[(x+16,112),(x+52,16),(x+104,16),(x+90,54),(x+70,54),(x+48,112)],renk+(255,)); poly(d,[(x+62,112),(x+78,70),(x+100,70),(x+118,16),(x+134,16),(x+98,112)],alt+(255,))
        txt(d,x+150,68,soz,fnt('BlackItalic',58 if len(soz)<12 else 44),renk+(255,))
    return im
AT=Image.new('RGB',(W,H*8))
for i,(a,b) in enumerate(SIRA):
    im=Image.new('RGB',(W*S,H*S)); im.paste(a,(0,0)); im.paste(b,(A*S,0)); AT.paste(im.resize((W,H),Image.LANCZOS),(0,i*H))
for i,v in enumerate([((6,16,14),(38,224,120),'DERBİ LİGİ',(22,140,86)),((10,8,34),(80,190,255),'BÜYÜK MAÇ',(120,70,240)),((34,4,14),(255,92,96),'SENİN SAHAN',(190,24,64))]): AT.paste(led(*v).resize((W,H),Image.LANCZOS),(0,(5+i)*H))
AT.save(OUT+'/pano.png',optimize=True); print(os.path.getsize(OUT+'/pano.png'))
