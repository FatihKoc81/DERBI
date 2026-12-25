"""Saha ve tribün dokuları: telefonda piksel başına hesap yerine hazır doku okunur (3.33).
python3 saha_tribun.py [çıkış]  →  cim.png (döşenen gürültü), saha.png (çeyrek saha: çizgi uzaklığı, aşınma), seyirci.png (kişi atlası)"""
import sys,os,numpy as np
from PIL import Image,ImageDraw,ImageFilter
OUT=sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../native/assets/saha'); os.makedirs(OUT,exist_ok=True)
R=np.random.default_rng(11)
def tile(n,lo,hi,ax=(1,1),p=1.0):
    """döşenebilir bant gürültü: lo..hi çevrim/doku"""
    fx=np.fft.rfftfreq(n)*n*ax[0]; fy=np.fft.fftfreq(n)[:,None]*n*ax[1]; f=np.hypot(fx,fy); a=np.where((f>=lo)&(f<=hi),1/np.maximum(f,1)**p,0)
    s=np.fft.irfft2(a*np.exp(2j*np.pi*R.random((n,n//2+1))),(n,n)); s=(s-s.mean())/s.std(); return np.clip(.5+s*.17,0,1)
n=512
A=np.stack([tile(n,1,14,p=1.1),tile(n,10,60,p=.8),tile(n,50,240,p=.3),tile(n,16,250,(1,.14),.4)],-1)
Image.fromarray((A*255).astype(np.uint8),'RGBA').save(OUT+'/cim.png',optimize=True)
# --- çeyrek saha: 0..61.44 m × 0..42.24 m, 6 cm/doku. R: çizgi kenarına uzaklık (0.5 = kenar, ±0.4 m), G: aşınma
W,H=1024,704; S=.06; x=(np.arange(W)+.5)*S; y=(np.arange(H)+.5)*S; X,Y=np.meshgrid(x,y); HX,HZ=54.,35.; LW=.12
D=np.full_like(X,9.); NX=np.zeros_like(X)      # NX: en yakın çizginin dikmesinin |x| bileşeni (piksel genişliği doğru eksende ölçülsün)
def ekle(d,nx,mask=True):
    global D,NX; m=(d<D)&mask; NX=np.where(m,np.abs(nx),NX); D=np.where(m,d,D)
def seg(ax,ay,bx,by):
    dx,dy=bx-ax,by-ay; L=dx*dx+dy*dy; t=np.clip(((X-ax)*dx+(Y-ay)*dy)/max(L,1e-9),0,1); ekle(np.hypot(X-ax-t*dx,Y-ay-t*dy)-LW/2,np.full_like(X,abs(dy)/np.sqrt(L)))
def arc(cx,cy,r,mask):
    q=np.hypot(X-cx,Y-cy); ekle(np.abs(q-r)-LW/2,(X-cx)/np.maximum(q,1e-6),mask)
def dot(cx,cy): ekle(np.hypot(X-cx,Y-cy)-.115,np.full_like(X,.7))
seg(0,HZ,HX,HZ); seg(HX,0,HX,HZ); seg(0,0,0,HZ); arc(0,0,9.15,X>-1); dot(0,0)
seg(HX-16.5,0,HX-16.5,20.16); seg(HX-16.5,20.16,HX,20.16); seg(HX-5.5,0,HX-5.5,9.16); seg(HX-5.5,9.16,HX,9.16); dot(HX-11,0)
arc(HX-11,0,9.15,X<HX-16.5); arc(HX,HZ,1.0,(X<HX)&(Y<HZ))
wm=np.exp(-(X-(HX-2.6))**2/7-Y**2/10)*.85+np.exp(-((X-(HX-11))**2+Y**2)/.9)*.6+np.exp(-(X-(HX-.6))**2/1.2-Y**2/4)*.6+np.exp(-(X*X+Y*Y)/5)*.35
im=np.stack([np.clip(.5-D/.8,0,1),np.clip(wm,0,1),NX],-1); Image.fromarray((im*255+.5).astype(np.uint8)).save(OUT+'/saha.png',optimize=True)
# --- seyirci atlası: 8 kişi × 2 duruş (üst sıra kollar aşağıda, alt sıra kollar havada). R gölge, G forma, B ten (kalan: saç/koyu), A örtü
cw,ch,Q=64,128,4; AT=np.zeros((ch*2,cw*8,4))
for pose in (0,1):
    for c in range(8):
        r=np.random.default_rng(100+c); w,h=cw*Q,ch*Q; u=(np.arange(w)+.5)/w-.5; v=1-(np.arange(h)+.5)/h; mx,my=np.meshgrid(u*.55/r.uniform(.9,1.1),v*1.15/r.uniform(.93,1.02))
        def box(cx,cy,bx,by,rr):
            qx=np.abs(mx-cx)-bx+rr; qy=np.abs(my-cy)-by+rr; return np.hypot(np.maximum(qx,0),np.maximum(qy,0))+np.minimum(np.maximum(qx,qy),0)-rr
        hx=r.uniform(-.012,.012); hr=.098; hd=np.hypot(mx-hx,(my-.93)*.9)-hr; bw=.17-(.62-my)*.05; qx=np.abs(mx)-bw+.07; qy=np.abs(my-.4)-.36+.07; bd=np.hypot(np.maximum(qx,0),np.maximum(qy,0))+np.minimum(np.maximum(qx,qy),0)-.07; nk=box(hx*.5,.79,.045,.05,.02)
        a1=np.minimum(box(.19,.9,.042,.2,.03),box(-.19,.9,.042,.2,.03)) if pose else np.full_like(mx,9.)
        nx=np.clip(mx/bw,-1,1); shade=.52+.48*np.sqrt(1-nx**2)-.12*nx
        if not pose: shade*=1-.32*np.clip(1-np.abs(np.abs(mx)-bw*.72)/.03,0,1)*(my<.7)
        shade*=.55+.45*np.clip((my-.08)/.37,0,1); cl=np.ones_like(mx); sk=np.zeros_like(mx)
        if c%3==1: s=np.abs(my-.5)<.05; shade=np.where(s,shade*1.35,shade)
        if c%4==2: s=np.abs(my-.68)<.04; shade=np.where(s,shade*.6,shade)
        vn=(my>.68)&(np.abs(mx)<.07-(.76-my)*.6); cl=np.where(vn,0,cl); sk=np.where(vn,.85,sk)
        m=(a1<0)&(bd>=0); hand=m&(my>1.04); cl=np.where(m,np.where(hand,0,1),cl); sk=np.where(m,np.where(hand,1,0),sk); shade=np.where(m,.82,shade)
        m=(nk<0)&(bd>=0)&(a1>=0); cl=np.where(m,0,cl); sk=np.where(m,1,sk); shade=np.where(m,.6,shade)
        m=hd<0; px=(mx-hx)/hr; py=(my-.93)*.9/hr; nz=np.sqrt(np.clip(1-px**2-py**2,0,1)); hl=.3+.25*r.random()-.25*(np.abs(px)>.55); hair=py>hl; cap=c in (3,6); eye=(np.abs(np.abs(px)-.36)<.14)&(np.abs(py-.06)<.08); mo=(np.abs(px)<.24)&(np.abs(py+.44)<.06)
        cl=np.where(m,np.where(hair&cap,.9,0),cl); sk=np.where(m,np.where(hair,0,1),sk); shade=np.where(m,(.5+.5*nz-.12*px)*(1-.42*eye-.22*mo),shade)
        d=np.minimum(np.minimum(np.minimum(hd,bd),nk),a1); al=(d<0)*1.
        t=np.stack([np.clip(shade,0,1),cl,sk,al],-1); t=t.reshape(ch,Q,cw,Q,4); wgt=t[...,3:].sum((1,3)); o=t.mean((1,3)); o[...,:3]=np.where(wgt>0,(t[...,:3]*t[...,3:]).sum((1,3))/np.maximum(wgt,1),0)
        # örtüsüz komşulara renk yay (mip kenarında koyu halka olmasın)
        for _ in range(6):
            z=wgt[...,0]>0; f=np.zeros_like(o[...,:3]); k=np.zeros(z.shape)
            for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)): f+=np.roll(o[...,:3]*z[...,None],(dy,dx),(0,1)); k+=np.roll(z,(dy,dx),(0,1))
            g=(~z)&(k>0); o[g,:3]=f[g]/k[g][:,None]; wgt[g]=1
        AT[pose*ch:(pose+1)*ch,c*cw:(c+1)*cw]=o
Image.fromarray((AT*255).astype(np.uint8),'RGBA').save(OUT+'/seyirci.png',optimize=True)
