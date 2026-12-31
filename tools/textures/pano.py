"""Reklam panoları ve LED şerit atlası (3.34). Bütün adlar ve çizimler kurgusaldır. python3 pano.py [çıkış]
2048×1024, 8 sıra (her sıra 14 m × 0.95 m): 0-4 saha kenarı panosu, 5-7 tribün önü LED şeridi."""
import sys,os,math,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
OUT=sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../native/assets/saha')
F=os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../native/assets/fonts/InterDisplay-')
W,H,S=2048,128,2
def fnt(k,s): return ImageFont.truetype(F+'Bold.otf',int(s*S))
def txt(d,x,y,s,f,c,anc='lm'): d.text((x*S,y*S),s,font=f,fill=c,anchor=anc)
def poly(d,p,c): d.polygon([(x*S,y*S) for x,y in p],fill=c)
# 3.36: yayın görünümü: tek renk LED pano, üstünde küçük, seyrek, temiz yazı (iki marka dönüşümlü). Adlar kurgusal.
def duz(zemin,yazi,adlar,isaret):
    im=Image.new('RGB',(W*S,H*S),zemin); d=ImageDraw.Draw(im,'RGBA'); w=W/4
    for k in range(4):
        ad=adlar[k%len(adlar)]; f=fnt('ExtraBold',52); b=d.textlength(ad,font=f)/S
        if b>w-150: f=fnt('ExtraBold',52*(w-150)/b); b=w-150
        x=k*w+(w-b-70)/2; isaret(d,x,yazi); txt(d,x+74,66,ad,f,yazi)
    return im
def i_kanat(d,x,c): poly(d,[(x,92),(x+22,38),(x+54,38),(x+45,60),(x+33,60),(x+20,92)],c); poly(d,[(x+30,92),(x+39,69),(x+52,69),(x+63,38),(x+72,38),(x+51,92)],c+(150,))
def i_halka(d,x,c): d.ellipse([(x+6)*S,38*S,(x+60)*S,92*S],outline=c,width=9*S); d.ellipse([(x+24)*S,56*S,(x+42)*S,74*S],fill=c)
def i_kare(d,x,c): poly(d,[(x+6,40),(x+30,40),(x+30,90),(x+6,90)],c); poly(d,[(x+36,40),(x+60,65),(x+36,90)],c)
SIRA=[((0,186,160),(255,255,255),['FK GAME','DERBİ LİGİ'],i_kanat),((240,242,246),(16,34,74),['FK GAME','KARTAL OTOMOTİV'],i_kare),
      ((14,26,62),(255,255,255),['MAVİYEL','YILDIZ SPOR'],i_halka),((118,66,196),(255,255,255),['BOĞAZYEL','ATLASVİRA'],i_kare),
      ((206,30,48),(255,255,255),['GÜNEŞÇİ','ANADOLU IŞIN'],i_halka)]
def led(zemin,renk,soz,alt):
    im=Image.new('RGB',(W*S,H*S),zemin); d=ImageDraw.Draw(im,'RGBA')
    for k in range(4):
        x=k*512
        # DERBİ işareti: eğik iki kanat (kendi çizimimiz)
        poly(d,[(x+16,112),(x+52,16),(x+104,16),(x+90,54),(x+70,54),(x+48,112)],renk+(255,)); poly(d,[(x+62,112),(x+78,70),(x+100,70),(x+118,16),(x+134,16),(x+98,112)],alt+(255,))
        txt(d,x+150,68,soz,fnt('BlackItalic',58 if len(soz)<12 else 44),renk+(255,))
    return im
AT=Image.new('RGB',(W,H*8))
for i,v in enumerate(SIRA):
    AT.paste(duz(*v).resize((W,H),Image.LANCZOS),(0,i*H))
for i,v in enumerate([((6,16,14),(38,224,120),'DERBİ LİGİ',(22,140,86)),((10,8,34),(80,190,255),'FK GAME',(120,70,240)),((34,4,14),(255,92,96),'SENİN SAHAN',(190,24,64))]): AT.paste(led(*v).resize((W,H),Image.LANCZOS),(0,(5+i)*H))
AT.save(OUT+'/pano.png',optimize=True); print(os.path.getsize(OUT+'/pano.png'))
