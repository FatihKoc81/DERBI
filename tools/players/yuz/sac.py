"""Saç: ortak kafa derisinden (bütün kafalarda aynı) büyütülen tutam kartları + kısa saç kabuğu. python3 sac.py <çıkış>
Çıktı: sac_<biçim>_<0 yakın|1 uzak>.bin, kabuk_<0|1>.bin. COLOR = (7/16, kökten uca t, tutam rastgelesi, yoğunluk)."""
import sys; from bas import *
from PIL import Image, ImageDraw
out=sys.argv[1]; TEXO=sys.argv[2] if len(sys.argv)>2 else TEX
def hline(p):
    """Saç çizgisi yüksekliği (gölgelendiricideki scalp_mask ile aynı)"""
    ax=np.abs(p[:,0]); z=p[:,2]; l=1.612+(1.733+.013*ss(.018,.05,ax)-1.612)*ss(.035,.112,z); sd=ss(.045,.066,ax)*ss(.03,.06,z)*(1-ss(.086,.100,z)); return l*(1-sd)+1.656*sd
def field(p):
    h=p[:,1]-hline(p); ear=(np.abs(p[:,0])>.0725)&(p[:,1]<1.703)&(p[:,2]>.004)&(p[:,2]<.063); return np.where(ear,-.01,h)
sk=(PT[T]==0).all(1); TS=T[sk]; Nn=normals(PC); F=field(PC); F[(HW<.6)]=-.02
cen=PC[TS].mean(1); fs=F[TS].min(1); TS=TS[fs>-.004]; cen=PC[TS].mean(1)
area=np.linalg.norm(np.cross(PC[TS[:,1]]-PC[TS[:,0]],PC[TS[:,2]]-PC[TS[:,0]]),axis=1)
def roots(n,sel,seed):
    r=np.random.default_rng(seed); w=area*np.clip(sel(cen),0,None); i=r.choice(len(TS),n*4,p=w/w.sum()); a,b=r.random((2,n*4)); s=a+b>1; a[s],b[s]=1-a[s],1-b[s]; w3=np.stack([1-a-b,a,b],1)[:,:,None]
    P=(PC[TS[i]]*w3).sum(1); N=(Nn[TS[i]]*w3).sum(1); ok=field(P)>.002; P,N=P[ok],N[ok]
    keep=[]; rad=np.sqrt(area.sum()*.5*(w>0).mean()/n)*.62           # basit Poisson seyreltme
    for k in range(len(P)):
        if len(keep)>=n: break
        if not keep or ((P[keep[-400:]]-P[k])**2).sum(1).min()>rad*rad: keep.append(k)
    return P[keep],N[keep],r
ref=np.where((PT==0)&(HW>.5))[0]; RP=PC[ref]; RN=Nn[ref]
def push(Q,dmin):
    """Q'yu kafa yüzeyinden en az dmin uzağa iter"""
    o=Q.copy()
    for c in range(0,len(Q),1500):
        q=Q[c:c+1500]; j=((q[:,None]-RP[None])**2).sum(-1).argmin(1); d=((q-RP[j])*RN[j]).sum(1); dm=dmin[c:c+1500]; o[c:c+1500]=q+RN[j]*np.clip(dm-d,0,None)[:,None]
    return o
def grow(P,N,r,flow,ln,lift,grav,wid,seg,coil=0.,cv=.0,mind=.0015):
    n=len(P); fl=flow(P); fl=fl-N*(fl*N).sum(1,keepdims=True); fl/=np.linalg.norm(fl,axis=1,keepdims=True)+1e-9
    L=ln(P)*r.uniform(.75,1.2,n); li=lift(P)*r.uniform(.8,1.2,n); d=N*li[:,None]+fl; d+=r.standard_normal((n,3))*cv; d/=np.linalg.norm(d,axis=1,keepdims=True); step=L/seg
    pts=[P-N*.001]; q=P.copy(); k0=P.copy(); ph=r.uniform(0,6.28,n); off=r.uniform(.6,1.5,n)
    for s in range(seg):
        t=(s+1)/seg; dd=d*(1-t*.55)[...] if 0 else d
        tgt=flow(q); j=((q[:,None]-RP[None,::3])**2).sum(-1).argmin(1); nn=RN[::3][j]; tgt=tgt-nn*(tgt*nn).sum(1,keepdims=True)*.7; tgt/=np.linalg.norm(tgt,axis=1,keepdims=True)+1e-9
        d=d*(1-.42*t)+tgt*(.42*t)+np.array([0,-1.,0])*(grav*t); d/=np.linalg.norm(d,axis=1,keepdims=True)
        q=q+d*step[:,None]; q=push(q,(mind+.0035*off*min(1,t*2.))); pts.append(q.copy())
    Q=np.stack(pts,1)                                                   # n×(seg+1)×3
    if coil>0:
        T_=np.gradient(Q,axis=1); T_/=np.linalg.norm(T_,axis=2,keepdims=True)+1e-9; u=np.cross(T_,N[:,None]+1e-3); u/=np.linalg.norm(u,axis=2,keepdims=True)+1e-9; v=np.cross(T_,u); a=ph[:,None]+np.arange(seg+1)[None]*1.75; Q=Q+(u*np.cos(a)[...,None]+v*np.sin(a)[...,None])*(coil*np.minimum(1,np.arange(seg+1)/2.))[None,:,None]
    return Q,N,wid(P)*r.uniform(.8,1.25,n),r
def cards(Q,N,w,r,tip=.45,dens=None):
    n,S,_=Q.shape; Tn=np.gradient(Q,axis=1); Tn/=np.linalg.norm(Tn,axis=2,keepdims=True)+1e-9; j=((Q.reshape(-1,3)[:,None]-RP[None,::3])**2).sum(-1).argmin(1) if n*S<4000 else np.concatenate([((c[:,None]-RP[None,::3])**2).sum(-1).argmin(1) for c in np.array_split(Q.reshape(-1,3),max(1,n*S//3000))])
    sn=RN[::3][j].reshape(n,S,3); out_=Q-np.array([0,1.70,.045]); out_/=np.linalg.norm(out_,axis=2,keepdims=True); up=sn*.5+out_*.5; roll=r.normal(0,.35,n); side=np.cross(Tn,up); side/=np.linalg.norm(side,axis=2,keepdims=True)+1e-9; fn=np.cross(side,Tn); side=side*np.cos(roll)[:,None,None]+fn*np.sin(roll)[:,None,None]
    tt=np.linspace(0,1,S); ww=w[:,None]*(1-(1-tip)*tt[None]**1.5)*np.minimum(1,.55+tt*2)[None]
    A=Q-side*(ww/2)[...,None]; B=Q+side*(ww/2)[...,None]; nrm=up+fn*.35; nrm/=np.linalg.norm(nrm,axis=2,keepdims=True); nA=nrm-side*.35; nB=nrm+side*.35
    col=r.integers(0,8,n); fl=r.random(n)<.5; u0=col/8+.004; u1=(col+1)/8-.004; u0,u1=np.where(fl,u1,u0),np.where(fl,u0,u1)
    P=np.stack([A,B],2).reshape(-1,3); NN=np.stack([nA,nB],2).reshape(-1,3); NN/=np.linalg.norm(NN,axis=1,keepdims=True)
    UV_=np.stack([np.stack([np.repeat(u0[:,None],S,1),np.repeat(u1[:,None],S,1)],2),np.repeat(np.repeat(tt[None,:,None],n,0),2,2)],-1).reshape(-1,2)
    rnd=np.repeat(r.random(n),S*2); t2=np.repeat(np.tile(tt,n),2); C=np.stack([np.full(len(P),7/16),t2,rnd,np.ones(len(P))],1)
    b=(np.arange(n)[:,None]*S*2+np.arange(S-1)[None]*2).reshape(-1); I=np.concatenate([np.stack([b,b+1,b+2],1),np.stack([b+1,b+3,b+2],1)])
    return dict(P=P,N=NN,UV=UV_,C=C,I=I,R=np.concatenate([np.repeat(Tn.reshape(-1,3),2,0),np.ones((len(P),1))],1))
def fin(m):
    n=len(m['P']); B=np.zeros((n,4),int); B[:,0]=5; W=np.zeros((n,4)); W[:,0]=1; m.update(B=B,W=W); return m
def join(ms):
    o={}; k=0; I=[]
    for m in ms: I.append(m['I']+k); k+=len(m['P'])
    for key in ms[0]:
        if key!='I': o[key]=np.concatenate([m[key] for m in ms])
    o['I']=np.concatenate(I); return o
A=lambda *v:np.array(v,float)
top=lambda p:ss(1.722,1.752,p[:,1]); ax_=lambda p:np.abs(p[:,0]); sg=lambda p:np.where(p[:,0]>=0,1.,-1.)
def F_fwd(p):   # öne doğru dağınık kısa
    return np.stack([.10*np.sin(p[:,2]*90+p[:,0]*60)+p[:,0]*2,-.25-0*p[:,0],np.full(len(p),1.)],1)
def F_side(p):  # yandan ayrık: soldan sağa ve arkaya
    s=np.where(p[:,0]>.034,1.,-1.); f=ss(.02,.12,p[:,2]); return np.stack([s*(1.0-.2*f),-.35*(1-top(p))-0.05,-.75+.25*f],1)
def F_back(p):  # öne kalkıp arkaya
    return np.stack([p[:,0]*3,-.35*(1-top(p)),np.full(len(p),-1.)],1)
def F_down(p):  # tepeden her yana
    c=p-A(0.008,1.79,.02); c[:,1]=np.minimum(c[:,1],-.02)*1.2; return c+A(0,-.02,.012)
def style(k,far):
    q=.19 if far else 1.; W=lambda a:(lambda p:np.full(len(p),a*(2.35 if far else 1.))); seg=3 if far else 5; r=[]
    if k==0:
        P,N,R=roots(int(1500*q),lambda c:top(c)+.03*ss(1.695,1.72,c[:,1])+.5*ss(.085,.105,c[:,2]),1); Q=grow(P,N,R,F_fwd,lambda p:.018+.013*top(p)-.007*ss(.09,.115,p[:,2]),lambda p:.42+.36*top(p)+.55*ss(.085,.11,p[:,2]),.06,W(.0060),seg,cv=.27); r=[Q]
    elif k==1:
        P,N,R=roots(int(1250*q),lambda c:(.35+top(c))*ss(1.655,1.68,c[:,1]),2); Q=grow(P,N,R,F_side,lambda p:.016+.036*top(p),lambda p:.18+.65*top(p)*ss(.0,.10,p[:,2]),.05,W(.0095),seg,cv=.06); r=[Q]
    elif k==2:
        P,N,R=roots(int(1150*q),lambda c:top(c)+.04*ss(1.695,1.72,c[:,1]),3); Q=grow(P,N,R,F_back,lambda p:.018+.030*top(p)*(.55+.45*ss(.03,.11,p[:,2])),lambda p:.20+.85*top(p)*ss(.05,.12,p[:,2]),.04,W(.0090),seg,cv=.05); r=[Q]
    elif k==3:
        P,N,R=roots(int(1500*q),lambda c:(.55+top(c))*ss(1.65,1.675,c[:,1]+.05*(c[:,2]<0))*(1-ss(1.712,1.700,c[:,1])*ss(.045,.055,c[:,2])),4); Q=grow(P,N,R,F_down,lambda p:.022+.016*top(p),lambda p:np.full(len(p),2.2),.0,W(.0062),3 if far else 7,coil=.0032 if not far else 0,cv=.5); r=[Q]
    elif k==4:
        P,N,R=roots(int(1500*q),lambda c:.6+top(c),5); Q=grow(P,N,R,F_down,lambda p:.036+.026*top(p)-.016*ss(.085,.115,p[:,2]),lambda p:.14+.34*top(p)+.5*ss(.085,.11,p[:,2]),.10,W(.0092),3 if far else 6,cv=.14,mind=.003); r=[Q]
    return fin(join([cards(*x,tip=.7 if k==3 else .4) for x in r]))
def sdir(P,N):
    d=F_down(P); d-=N*(d*N).sum(1,keepdims=True); return d/(np.linalg.norm(d,axis=1,keepdims=True)+1e-9)
def write3(p,m):
    dpm.write(p,m); b=bytearray(open(p,'rb').read()); b[:4]=b'DPM3'; open(p,'wb').write(bytes(b))
def shell(layers,dec):
    """kısa saç kabuğu"""
    I=TS if not dec else TS; I=I[F[I].max(1)>.0005]; u,i=np.unique(I.reshape(-1),return_inverse=True); P=PC[u]; N=Nn[u]; h=F[u]; t=ss(0,.030,h)*(1-.8*ss(.074,.100,P[:,2])*ss(.040,.058,np.abs(P[:,0]))*(1-ss(1.718,1.745,P[:,1]))); de=np.hypot(np.maximum(0,P[:,1]-1.703),np.maximum(0,np.maximum(.004-P[:,2],P[:,2]-.063))); t=np.where((np.abs(P[:,0])>.062)&(P[:,2]<.082),t*ss(0,.014,de),t); tp=ss(1.628,1.752,P[:,1]); ps=[]
    for l in range(layers):
        ps.append(dict(P=P,N=N,UV=proj(P),C=np.stack([np.full(len(P),7/16),np.full(len(P),(l+1)/layers),t,tp],1),R=np.concatenate([sdir(P,N),tp[:,None]],1),I=i.reshape(-1,3)))
    return fin(join(ps))
if __name__=='__main__':
    os.makedirs(out,exist_ok=True)
    for f in (0,1):
        for k in range(5): m=style(k,f); write3(f'{out}/sac_{k}_{f}.bin',m); print('saç',k,f,len(m['P']),len(m['I']))
        m=shell(8 if f==0 else 1,f); write3(f'{out}/kabuk_{f}.bin',m); print('kabuk',f,len(m['P']),len(m['I']))
    # tutam dokusu: 8 sütun, kök üstte. R örtü, G tel açıklığı, B tel rastgelesi
    S2=2; w,h=1024*S2,512*S2; R=np.random.default_rng(3); C=[Image.new('L',(w,h),0) for _ in range(3)]; D=[ImageDraw.Draw(c) for c in C]
    for c in range(8):
        x0=c*w/8; bw=w/8; n=[46,40,52,34,44,38,50,30][c]
        for i in np.argsort(R.random(n)):
            a=R.normal(.5,.19); a=np.clip(a,.06,.94); b=.5+(a-.5)*R.uniform(.55,1.1)+R.normal(0,.05); ln=R.uniform(.62,1.0); wv=R.normal(0,.03); ph=R.uniform(0,6); K=26; tt=np.linspace(0,1,K); xs=x0+bw*np.clip(a+(b-a)*tt+wv*np.sin(tt*4+ph),.03,.97); ys=tt*ln*h; lv=int(R.uniform(90,255)); rv=int(R.uniform(0,255)); w0=R.uniform(3.4,6.5)
            for k in range(K-1):
                wd=max(1,int(round(w0*(1-tt[k]**2.2)+.6))); p=[(xs[k],ys[k]),(xs[k+1],ys[k+1])]; D[0].line(p,fill=255,width=wd); D[1].line(p,fill=lv,width=wd+1); D[2].line(p,fill=rv,width=wd+1)
    im=Image.merge('RGB',[c.resize((1024,512),Image.LANCZOS) for c in C]); im.save(f'{TEXO}/tutam.png')
