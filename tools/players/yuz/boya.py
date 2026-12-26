"""Yüz dokuları (kanonik açılım): yuz_a: R açıklık, G kan rengi, B kabartma, A dudak. yuz_b: R sakal telleri (sıra), G kirli sakal noktaları,
B sakal bölgesi, A saç dibi telleri. kas.png: dört kaş biçimi (kanal başına bir). Hepsi betikle çizilir; yalnız geniş ton farkı CC0 deri dokusundan."""
import sys; from bas import *
from PIL import Image, ImageDraw, ImageFilter
OUT=sys.argv[1] if len(sys.argv)>1 else TEX
N=2048; R=np.random.default_rng(7)
def blur(a,s):
    n=a.shape[0]; fx=np.fft.rfftfreq(a.shape[1]); fy=np.fft.fftfreq(n)[:,None]; return np.fft.irfft2(np.fft.rfft2(a)*np.exp(-2*np.pi**2*s*s*(fx*fx+fy*fy)),a.shape).astype(np.float32)
def noise(s,seed,n=N):
    r=np.random.default_rng(seed); k=max(4,int(n/s)); a=np.asarray(Image.fromarray(r.standard_normal((k+4,k+4)).astype(np.float32),'F').resize((n+int(4*s),n+int(4*s)),Image.BICUBIC))[:n,:n]; return a/a.std()
# --- konum haritası
uvv=proj(PC)*N; keep=(PT[T]==0).all(1)&(np.abs(uvv[T]-uvv[T][:,:1]).max((1,2))<300); front=normals(PC)
pos=np.zeros((N,N,3),np.float32); ouv=np.zeros((N,N,2),np.float32); dep=np.full((N,N),-1.,np.float32)
rad=np.linalg.norm(PC-CEN,axis=1)
for t in T[keep]:
    x,y=uvv[t].T; x0,x1=max(int(x.min()),0),min(int(x.max())+1,N-1); y0,y1=max(int(y.min()),0),min(int(y.max())+1,N-1); d=(x[1]-x[0])*(y[2]-y[0])-(x[2]-x[0])*(y[1]-y[0])
    if abs(d)<1e-6: continue
    gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); u=((gx-x[0])*(y[2]-y[0])-(x[2]-x[0])*(gy-y[0]))/d; v=((x[1]-x[0])*(gy-y[0])-(gx-x[0])*(y[1]-y[0]))/d; w=1-u-v
    q=w*rad[t[0]]+u*rad[t[1]]+v*rad[t[2]]; b=dep[y0:y1+1,x0:x1+1]; o=(u>=-.02)&(v>=-.02)&(w>=-.02)&(q>b); b[o]=q[o]
    for A,V in ((pos,PC),(ouv,UV)): A[y0:y1+1,x0:x1+1][o]=(w[...,None]*V[t[0]]+u[...,None]*V[t[1]]+v[...,None]*V[t[2]])[o]
ok=dep>0
def fill(A,ok):
    A=A*ok[...,None]; W=ok.astype(np.float32); s=2
    out=A.copy(); w=W.copy()
    for s in (2,6,20,60):
        b=np.stack([blur(A[...,k],s) for k in range(A.shape[2])],-1); bw=blur(W,s); m=(w<.5)&(bw>1e-3); out[m]=(b/np.maximum(bw,1e-6)[...,None])[m]; w[m]=1
    return out
pos=fill(pos,ok); x,y,z=pos[...,0],pos[...,1],pos[...,2]; ax=np.abs(x)
np.save('/tmp/pos.npy',pos)
def g(cx,cy,sx,sy): return np.exp(-((ax-cx)/sx)**2-((y-cy)/sy)**2)
Fz=ss(.06,.11,z)
# --- 3.39 ten: CC0 fotoğraf dokuları (MakeHuman topluluğu) olduğu gibi yüzün açılımına taşınır; saçlı deri çevredeki tenle doldurulur
def foto(ad):
    src=np.asarray(Image.open(f'{TEX}/{ad}.jpg').convert('RGB')).astype(np.float32)/255; src=src**2.2; M_=1024
    iu=np.clip(ouv*M_-.5,1,M_-3); i0=np.floor(iu).astype(int); f=iu-i0
    w=lambda t:(((-.5*t+1)*t-.5)*t,((1.5*t-2.5)*t)*t+1,((-1.5*t+2)*t+.5)*t,((.5*t-.5)*t)*t)          # Catmull-Rom: büyütmede yumuşak ama net
    wx=w(f[...,0]); wy=w(f[...,1]); o=np.zeros((N,N,3),np.float32)
    for j in range(4):
        for i in range(4): o+=src[i0[...,1]+j-1,i0[...,0]+i-1]*(wx[i]*wy[j])[...,None]
    return np.clip(o,.002,1)
hat=1.612+(1.728-1.612)*ss(.035,.112,z); kulak=(ax>.0705)&(y<1.704)&(z>.0)&(z<.080)
def dolgu(p,m):
    """çek-it: maske dışı, en yakın ölçekten sıçramasız dolar"""
    m=m.astype(np.float32); a=[(p*m[...,None],m)]
    while a[-1][0].shape[0]>4:
        q,w=a[-1]; d=lambda t:(t[::2,::2]+t[1::2,::2]+t[::2,1::2]+t[1::2,1::2])*.25
        q=np.stack([d(q[...,k]) for k in range(3)],-1); w=d(w); a.append((q,w))
    g0=(p*m[...,None]).sum((0,1))/m.sum(); r=np.where(a[-1][1][...,None]>1e-4,a[-1][0]/np.maximum(a[-1][1],1e-4)[...,None],g0)
    for q,w in a[-2::-1]:
        n=q.shape[0]; u=np.stack([np.asarray(Image.fromarray(r[...,k].astype(np.float32),'F').resize((n,n),Image.BICUBIC)) for k in range(3)],-1); r=np.maximum(q+u*(1-np.clip(w,0,1))[...,None],0)
    return r
def temiz(p,pay,koyu):
    """saçlı deri ve doku sınırı dışı: yüz teninden yumuşak dolgu"""
    m=ok&((y<hat-pay)|kulak); m&=(y>1.50); m&=~((ax<.022)&(np.abs(z-.13)<0)); 
    if koyu: m&=(z>.076+.03*ss(1.60,1.57,y))
    q=dolgu(p,m); k=blur(m.astype(np.float32),9)[...,None]; k=np.clip(k*2-1,0,1)*m[...,None]; return p*k+q*(1-k)
on=(z>.105)&(y>1.575)&(y<1.72)&ok
def isle(p,pay,koyu=False):
    p=temiz(p,pay,koyu); ort=np.median(p[on],0); return p/ort,ort
F1,o1=isle(foto('skin_caucasian_male'),.004); F2,o2=isle(foto('skin_caucasian_male2'),.004); F3,o3=isle(foto('skin_african_male'),.016,True)
A1=F1*.35+F2*.65; A2=np.clip(F3,.02,4)**.62; A2/=np.median(A2[on],0); g_=A2.mean(-1,keepdims=True); A2=g_+(A2-g_)*.55      # koyu tende fotoğrafın karşıtlığı yumuşar
# --- dudak
gy=1.6106-3*x*x; q=np.clip(1-(ax/.0262)**2,0,1); top=gy+.0082*q**.62-.0011*np.exp(-(x/.0032)**2)+.0006*np.exp(-((ax-.006)/.003)**2); bot=gy-.0112*q**.55
# dudak maskesi fotoğraftan: kırmızılık oranı (elle çizilmiş yay değil)
kz=F1[...,0]/np.maximum(F1[...,1],1e-3); kz=blur(kz.astype(np.float32),2); bol=(z>.128)*(ax<.0285)*(y>1.594)*(y<1.624); print('dudak esik',np.percentile(kz[(bol>0)&ok],[5,30,50,70,90,95]))
lip=ss(1.13,1.25,kz)*bol; lip=blur(lip.astype(np.float32),2.5)
# --- kabartma
H=np.zeros((N,N),np.float32)
pore=-np.clip(noise(3.4,1)-.9,0,3)*.55-np.clip(noise(5.2,2)-1.2,0,3)*.5; zone=.35+.65*np.clip(g(.0,1.645,.03,.02)+g(.035,1.645,.022,.022)+.7*g(0,1.72,.05,.02)+.6*g(0,1.575,.03,.015),0,1)
fine=noise(2.3,3)*.13+noise(7,4)*.16+noise(16,5)*.14
H+=(pore*zone+fine)*(1-lip)
def groove(pts,w,d,soft=1.0):
    """3B noktalardan geçen yumuşak çizgi (iki yana)."""
    a=np.zeros((N//2,N//2),np.float32); im=Image.new('F',(N//2,N//2),0); dr=ImageDraw.Draw(im); pts=np.array(pts,float); t=np.linspace(0,1,len(pts)); tt=np.linspace(0,1,60); c=np.stack([np.interp(tt,t,pts[:,k]) for k in range(3)],1)
    c[1:-1]=(c[:-2]+c[1:-1]*2+c[2:])/4
    for sd in (1,-1):
        u=proj(c*[sd,1,1])*(N//2); tap=np.sin(np.linspace(.12,np.pi-.12,60))
        for i in range(59): dr.line([tuple(u[i]),tuple(u[i+1])],fill=float(tap[i]),width=max(1,int(w)))
    b=np.asarray(Image.fromarray(blur(np.asarray(im),w*.6*soft)).resize((N,N),Image.BICUBIC)); return -d*b/max(b.max(),1e-6)
near=lambda px,py: np.array([px,py,float(np.median(PC[(np.hypot(np.abs(PC[:,0])-px,PC[:,1]-py)<.006)&(PC[:,2]>.06)&(PT==0)][:,2]))])
C=lambda *p:[near(*q) for q in p]
W=np.zeros((N,N),np.float32)
W+=groove(C((.0175,1.648),(.023,1.638),(.0285,1.624),(.031,1.610)),9,1.1,2.2)          # burun-dudak kıvrımı
W+=groove(C((.014,1.676),(.022,1.668),(.034,1.6655),(.043,1.669)),6,.5,2.2)             # göz altı
for yy in (1.684,1.6795,1.675): W+=groove(C((.0475,yy*.5+1.6805*.5),(.0545,yy)),2,.7)       # kaz ayağı
H+=W*.7
crease=np.sin((np.sign(x)*np.arcsin(np.clip(ax/.03,0,1))*48+noise(26,9)*1.3)+(y-gy)*np.sign(x)*380)*.5+noise(4,10)*.35; H+=crease*lip*.9
kn=np.hypot(*np.gradient(lip)); H+=22*kn*(y<1.632)*(np.abs(y-gy)>.003)      # dudak kenarı
# --- renk: fotoğraf + gözle seçilmeyen ince benek; yüz ortalamasına bölünmüş (doğrusal), 0..2 aralığı sRGB olarak saklanır
bn=1+.016*noise(38,11)+.014*noise(90,12)+.016*noise(12,13)+.014*noise(5,17)+.03*np.clip(pore,-2,0)*zone
def yaz(A,al,ad):
    c=np.clip(A*bn[...,None]*.5,0,1)**(1/2.2); Image.fromarray((np.concatenate([c,np.clip(al,0,1)[...,None]],-1)*255+.5).astype(np.uint8),'RGBA').save(f'{OUT}/{ad}.png')
yaz(A1,lip,'yuz_a'); yaz(A2,.5+H*.11,'yuz_d'); print('ten ortalamaları',o1,o2,o3)
# --- teller
SS=2; M2=N*SS
P0=PC; vis=(PT==0); tri=T[keep]; cen=P0[tri]; area=np.linalg.norm(np.cross(cen[:,1]-cen[:,0],cen[:,2]-cen[:,0]),axis=1)
def scatter(n,sel,seed):
    r=np.random.default_rng(seed); w=area*sel(cen.mean(1)); i=r.choice(len(tri),n,p=w/w.sum()); a,b=r.random((2,n)); s=a+b>1; a[s],b[s]=1-a[s],1-b[s]
    return cen[i,0]*(1-a-b)[:,None]+cen[i,1]*a[:,None]+cen[i,2]*b[:,None],front[tri[i,0]],r
def strands(P,Nn,dirf,ln,r,width=2,curl=.25,rank=None):
    im=Image.new('L',(M2,M2),0); d=ImageDraw.Draw(im); D=dirf(P); D+=r.standard_normal(D.shape)*.22; D-=Nn*(D*Nn).sum(1,keepdims=True); D/=np.linalg.norm(D,axis=1,keepdims=True)+1e-9; side=np.cross(Nn,D); c=r.standard_normal(len(P))*curl; ln=ln(P)*r.uniform(.6,1.25,len(P)); rk=r.random(len(P)) if rank is None else rank
    o=np.argsort(rk); K=5; tt=np.linspace(0,1,K); Q=np.stack([P+D*(ln*t)[:,None]+side*(ln*t*t*c)[:,None] for t in tt],1); u=proj(Q)*M2
    for i in o:
        if np.abs(u[i]-u[i,0]).max()>400: continue
        v=int(40+215*rk[i]); d.line([tuple(p) for p in u[i]],fill=v,width=width)
    return np.asarray(im.resize((N,N),Image.BOX)).astype(np.float32)/255
beard_area=lambda q:(q[:,1]<1.70)*(q[:,1]>1.505)*(q[:,2]>-.01)
def bdir(P):
    a=np.abs(P[:,0]); s=np.sign(P[:,0]); m=ss(1.606,1.614,P[:,1])*ss(.034,.026,a)*(P[:,2]>.12); D=np.stack([-s*.15+0*a,-1+0*a,.25+0*a],1); return D*(1-m)[:,None]+np.stack([s*(.35+a*22),-.8+0*a,0*a],1)*m[:,None]
# 3.39 döşenen kıl: R sıra (eşikle seyrelir), G ton, B çok kısa kirli sakal. 25 mm'lik yama, aşağı yatık, uçta incelir
K_=512; SK=3; kim=[Image.new('L',(K_*SK,K_*SK),0) for _ in range(3)]; kd=[ImageDraw.Draw(q) for q in kim]; r=np.random.default_rng(41); n=5200; rk=np.sort(r.random(n)); kx,ky=r.random((2,n))*K_*SK; an=np.pi/2+r.normal(0,.30,n); cv=r.normal(0,.5,n); ln=r.uniform(38,86,n)*SK; tn=r.integers(60,255,n)
for i in range(n):
    t=np.linspace(0,1,6); q=np.cumsum(np.stack([np.cos(an[i]+cv[i]*t),np.sin(an[i]+cv[i]*t)],1)*ln[i]/6,0); q=np.concatenate([[[0,0]],q])+[kx[i],ky[i]]
    for ox in (-K_*SK,0,K_*SK):
        for oy in (-K_*SK,0,K_*SK):
            p=q+[ox,oy]
            if p.max()<0 or p.min(0).max()>K_*SK or p.max(0).min()<0: continue
            for j in range(6):
                w=max(1,int(round(4.6*(1-(j/6)**2))));
                kd[0].line([tuple(p[j]),tuple(p[j+1])],fill=int(30+225*rk[i]),width=w); kd[1].line([tuple(p[j]),tuple(p[j+1])],fill=int(tn[i]*(.55+.45*j/5)),width=w)
n=2600; kx,ky=r.random((2,n))*K_*SK; an=np.pi/2+r.normal(0,.5,n); rk=np.sort(r.random(n))
for i in range(n):
    e=np.array([np.cos(an[i]),np.sin(an[i])])*r.uniform(5,12)*SK
    for ox in (-K_*SK,0,K_*SK):
        for oy in (-K_*SK,0,K_*SK): kd[2].line([(kx[i]+ox,ky[i]+oy),(kx[i]+e[0]+ox,ky[i]+e[1]+oy)],fill=int(40+215*rk[i]),width=6)
Image.merge('RGB',[q.resize((K_,K_),Image.LANCZOS) for q in kim]).save(f'{OUT}/kil.png')
scalp=lambda q:(q[:,1]>1.60)*1.
def sdir(P):
    d=P-np.array([0,1.785,.02]); return d
P,Nn,r=scatter(42000,scalp,23); sc=strands(P,Nn,sdir,lambda P:np.full(len(P),.0055),r,width=2,curl=.15)
# sakal bölgesi (tam sakal): yanak çizgisi, boyun çizgisi, bıyık boşlukları
edge=1.660+(1.6170-1.660)*ss(.045,.112,z); m=ss(edge+.010,edge-.012,y)*ss(1.522,1.560,y+(z-.09)*.12)*ss(.000,.024,z)
bu=1.6305-7.5*ax*ax-.0016*np.exp(-(ax/.004)**2); biyik=ss(bu+.0012,bu-.0028,y)*ss(.0375,.0315,ax)*ss(.105,.125,z)*(.50+.40*ss(.0010,.008,ax)); m=np.maximum(m,biyik)      # bıyık: burun altından ağız köşesine incelir
qd=(ax/.0300)**2+((y-gy)/np.where(y>gy,.0098,.0128))**2; m*=ss(.95,1.35,qd)+(z<.11)*(1-ss(.95,1.35,qd))
m*=1-.55*np.exp(-((y-1.5945)/.0045)**2)*ss(.005,.011,ax)*ss(.030,.018,ax)*(z>.11); m=np.clip(m,0,1)*(1-lip); m*=1-ss(.0735,.0755,ax)*(z>.012)*(y>1.62)
region=np.clip(blur(m,5),0,1)
B=np.stack([region,sc,region*0],-1); Image.fromarray((np.clip(B,0,1)*255+.5).astype(np.uint8),'RGB').resize((1024,1024),Image.BOX).save(f'{OUT}/yuz_b.png')
# --- kaşlar: yerel çerçeve u: burundan şakağa (ax .006..066), v: y 1.680..1.716
BW,BH=1024,614; S2=4; out=[]
def brow(seed,thick,arch,n,bushy,ln):
    im=Image.new('L',(BW*S2//2*1,BH*S2//2),0); d=ImageDraw.Draw(im); w,h=im.size; r=np.random.default_rng(seed); t=r.beta(1.05,1.15,n); mid=.0
    yc=1.6935+arch*np.sin(np.clip(t/.72,0,1)*np.pi/2)*.0055-np.clip(t-.62,0,1)*.0185*(1+arch*.2); half=thick*np.interp(t,[0,.12,.45,.7,1],[.0030,.0042,.0040,.0030,.0007]); off=r.uniform(-1,1,n); xx=.0095+t*.0485; yy=yc+off*half
    ang=np.interp(t,[0,.1,.3,.6,1],[1.35,.95,.42,.02,-.42])-off*.30*np.interp(t,[0,.3,1],[.2,1,.6])+r.normal(0,.10+.16*bushy,n); l=ln*np.interp(t,[0,.2,.7,1],[.0062,.0080,.0075,.0048])*r.uniform(.6,1.2,n); X=lambda a:(a-.006)/.060*w; Y=lambda b:(1.716-b)/.036*h
    fade=np.interp(t,[0,.06,.9,1],[.55,1,1,.6])
    for i in np.argsort(r.random(n)):
        c=r.normal(0,.25); p=[(X(xx[i]+l[i]*k*np.cos(ang[i]-c*k)),Y(yy[i]+l[i]*k*np.sin(ang[i]-c*k))) for k in (0,.35,.7,1)]; v=int(255*r.uniform(.62,1)*fade[i]); d.line(p[:3],fill=v,width=3); d.line(p[2:],fill=int(v*.8),width=2)
    return np.asarray(im.resize((BW,BH),Image.LANCZOS))
for a in ((1,1.0,.9,640,.3,1.0),(2,1.25,.45,860,.6,1.05),(3,.82,1.3,560,.2,.95),(4,1.2,.7,900,.9,1.1)): out.append(brow(*a))
K=np.stack(out,-1); Image.fromarray(K,'RGBA').save(f'{OUT}/kas.png')
v2=np.concatenate([region,sc,sc,region],1); v=np.concatenate([A1[...,1]*.5,A2[...,1]*.5,lip,.5+H*.11],1); o=Image.fromarray((np.clip(np.concatenate([v,v2]),0,1)*255).astype(np.uint8)).resize((2000,1000),3); o.save('/tmp/yuz_a.jpg'); Image.fromarray(np.concatenate(out,1)).save('/tmp/yuz_b.jpg')
