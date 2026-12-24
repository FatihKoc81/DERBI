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
# --- geniş ton: CC0 fotoğraf dokusunun yüz parçası (düşük frekans)
src=np.asarray(Image.open(f'{TEX}/skin_caucasian_male2.jpg').convert('RGB').filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32)/255
src=src**2.2; iu=np.clip(ouv*1024-.5,0,1022.99); i0=iu.astype(int); f=iu-i0
smp=lambda dx,dy: src[i0[...,1]+dy,i0[...,0]+dx]
ph=(smp(0,0)*((1-f[...,:1])*(1-f[...,1:]))+smp(1,0)*(f[...,:1]*(1-f[...,1:]))+smp(0,1)*((1-f[...,:1])*f[...,1:])+smp(1,1)*(f[...,:1]*f[...,1:]))*ok[...,None]
ph=fill(ph,ok); L=ph@np.array([.3,.59,.11]); ref=np.median(L[(z>.1)&ok]); lum=np.clip(blur(L.astype(np.float32),2)/ref,.35,1.35); rg=blur(ph[...,0]/np.maximum(ph[...,1],1e-3),3); rg/=np.median(rg[(z>.1)&ok])
hair=ss(1.70,1.74,y)*ss(.13,.05,z*0+np.where(y>1.745,0,z)); kk=(1-ss(1.700,1.722,y))*(.2+.34*ss(.03,.09,z)); lum=1+(lum-1)*kk
red=np.clip((rg-1)*.45,-.12,.3)*(1-ss(1.700,1.722,y))*(.2+.8*ss(.05,.1,z))
# --- dudak
gy=1.6106-3*x*x; q=np.clip(1-(ax/.0262)**2,0,1); top=gy+.0082*q**.62-.0011*np.exp(-(x/.0032)**2)+.0006*np.exp(-((ax-.006)/.003)**2); bot=gy-.0112*q**.55
lip=ss(-.0006,.0009,np.minimum(top-y,y-bot))*(z>.135)*(ax<.0262); lip=blur(lip,1.5)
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
W+=groove(C((.0175,1.648),(.023,1.638),(.0285,1.624),(.031,1.610)),7,2.2,1.5)          # burun-dudak kıvrımı
W+=groove(C((.031,1.606),(.0325,1.598),(.031,1.590)),5,.8,1.5)
W+=groove(C((.014,1.676),(.022,1.668),(.034,1.6655),(.043,1.669)),5,1.3,1.6)             # göz altı
W+=groove(C((.018,1.671),(.027,1.6625),(.036,1.661)),7,.8,2)
for k,(yy,d) in enumerate(((1.7155,.8),(1.7235,1.1),(1.7315,.9),(1.739,.5))): W+=groove(C((.0005,yy-.0008),(.012,yy+.0006),(.026,yy+.0012),(.042,yy-.0022)),3,d,1.3)
for yy in (1.684,1.6795,1.675): W+=groove(C((.0475,yy*.5+1.6805*.5),(.0545,yy)),2,.7)       # kaz ayağı
W+=groove(C((.0045,1.688),(.0052,1.697),(.0060,1.705)),3,1.0,1.3)                       # kaş arası
W+=groove(C((.0005,1.6925),(.007,1.6905)),2,.5)
W+=groove(C((.0005,1.5905),(.010,1.5895),(.018,1.592)),6,1.6,1.6)                        # dudak altı
H+=W*1.5
crease=np.sin((np.sign(x)*np.arcsin(np.clip(ax/.03,0,1))*48+noise(26,9)*1.3)+(y-gy)*np.sign(x)*380)*.5+noise(4,10)*.35; H+=crease*lip*.9
H+=2.0*blur(((np.minimum(top-y,y-bot)>-.0008)&(np.minimum(top-y,y-bot)<.0006)&(ax<.024)&(z>.135)).astype(float),2)      # dudak kenarı
# --- açıklık / kızarıklık ayrıntısı
lum=lum*(1+.018*noise(38,11)+.016*noise(90,12)+.014*noise(12,13)+.02*np.clip(pore,-2,0)*zone+.035*W)
lum*=1-.55*np.exp(-((y-gy)/.0009)**2)*(ax<.0265)*(z>.13)                                   # dudak arası
eye=np.exp(-(((ax-.031)/.021)**2+((y-1.682)/.0115)**2)**2)*Fz; lum*=1-.05*eye; red+=.08*eye
red+=.22*g(0,1.643,.016,.011)*Fz+.15*g(.044,1.645,.018,.017)*Fz+.022*noise(60,14)+.018*noise(22,15)+.10*(ax>.077)*(z>.0)*(y<1.72)*(y>1.62)-.05*g(0,1.72,.06,.02)+.06*g(0,1.575,.02,.012)
fre=np.clip(noise(9,16)-1.7,0,2)*g(.03,1.655,.035,.018)
red=red*(1-lip)
A=np.stack([np.clip(lum*.5,0,1),np.clip(.5+red*.6,0,1),np.clip(.5+H*.11,0,1),np.clip(lip,0,1)],-1); Image.fromarray((A*255+.5).astype(np.uint8),'RGBA').save(f'{OUT}/yuz_a.png')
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
P,Nn,r=scatter(52000,beard_area,21); br=strands(P,Nn,bdir,lambda P:np.where((P[:,1]>1.606)&(P[:,2]>.12)&(np.abs(P[:,0])<.032),.0045,.0058),r,width=1)
P,Nn,r=scatter(90000,beard_area,22); st=strands(P,Nn,bdir,lambda P:np.full(len(P),.0005),r,width=1)
scalp=lambda q:(q[:,1]>1.60)*1.
def sdir(P):
    d=P-np.array([0,1.785,.02]); return d
P,Nn,r=scatter(42000,scalp,23); sc=strands(P,Nn,sdir,lambda P:np.full(len(P),.0055),r,width=2,curl=.15)
# sakal bölgesi (tam sakal): yanak çizgisi, boyun çizgisi, bıyık boşlukları
edge=1.664+(1.6195-1.664)*ss(.045,.112,z); m=ss(edge+.004,edge-.012,y)*ss(1.518,1.545,y+(z-.09)*.12)*ss(-.004,.02,z)
mu=np.exp(-((y-(1.6212-ax*ax*9))/.0062)**4)*ss(.036,.027,ax)*(z>.12)*(.55+.45*ss(.0008,.006,ax)); m=np.maximum(m*(1-ss(.0355,.029,ax)*ss(1.5935,1.600,y)*(z>.12)*(y<1.632)),mu)
soul=ss(.0045,.002,ax)*ss(1.600,1.596,y)*ss(1.58,1.586,y)*(z>.12); under=np.exp(-((y-1.5925)/.0048)**2)*ss(.004,.010,ax)*ss(.026,.016,ax)*(z>.12); m=np.clip(np.maximum(m,soul*.8)-under*.75,0,1)*(1-lip); m*=1-ss(.0735,.0755,ax)*(z>.012)*(y>1.62)
region=np.clip(blur(m,5),0,1)
B=np.stack([br,st,region,sc],-1); Image.fromarray((np.clip(B,0,1)*255+.5).astype(np.uint8),'RGBA').save(f'{OUT}/yuz_b.png')
# --- kaşlar: yerel çerçeve u: burundan şakağa (ax .006..066), v: y 1.680..1.716
BW,BH=1024,614; S2=3; out=[]
def brow(seed,thick,arch,n,bushy,ln):
    im=Image.new('L',(BW*S2//2*1,BH*S2//2),0); d=ImageDraw.Draw(im); w,h=im.size; r=np.random.default_rng(seed); t=r.beta(1.05,1.15,n); mid=.0
    yc=1.6935+arch*np.sin(np.clip(t/.72,0,1)*np.pi/2)*.0055-np.clip(t-.62,0,1)*.0185*(1+arch*.2); half=thick*np.interp(t,[0,.12,.45,.7,1],[.0030,.0042,.0040,.0030,.0007]); off=r.uniform(-1,1,n); xx=.0095+t*.0485; yy=yc+off*half
    ang=np.interp(t,[0,.1,.3,.6,1],[1.35,.95,.42,.02,-.42])-off*.30*np.interp(t,[0,.3,1],[.2,1,.6])+r.normal(0,.10+.16*bushy,n); l=ln*np.interp(t,[0,.2,.7,1],[.0062,.0080,.0075,.0048])*r.uniform(.6,1.2,n); X=lambda a:(a-.006)/.060*w; Y=lambda b:(1.716-b)/.036*h
    fade=np.interp(t,[0,.06,.9,1],[.55,1,1,.6])
    for i in np.argsort(r.random(n)):
        c=r.normal(0,.25); p=[(X(xx[i]+l[i]*k*np.cos(ang[i]-c*k)),Y(yy[i]+l[i]*k*np.sin(ang[i]-c*k))) for k in (0,.35,.7,1)]; v=int(255*r.uniform(.62,1)*fade[i]); d.line(p[:3],fill=v,width=4); d.line(p[2:],fill=int(v*.8),width=2)
    return np.asarray(im.resize((BW//2,BH//2),Image.LANCZOS))
for a in ((1,1.0,.9,620,.3,1.0),(2,1.35,.45,900,.6,1.1),(3,.78,1.5,520,.2,.95),(4,1.55,.8,1150,1.0,1.2)): out.append(brow(*a))
K=np.stack(out,-1); Image.fromarray(K,'RGBA').save(f'{OUT}/kas.png')
v=np.concatenate([A[...,k] for k in range(4)],1); v2=np.concatenate([B[...,k] for k in range(4)],1); o=Image.fromarray((np.clip(np.concatenate([v,v2]),0,1)*255).astype(np.uint8)).resize((2000,1000),3); o.save('/tmp/yuz_a.jpg'); Image.fromarray(np.concatenate(out,1)).save('/tmp/yuz_b.jpg')
