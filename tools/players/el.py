"""3.39 eller: açık ve gergin duran parmakları gerçek, gevşek ele çevirir ve parmak kemiklerini ağırlıklandırır.
python3 el.py <klasör>   (body_V_0.bin ve body_V_1.bin yerinde değişir; ikinci kez uygulanmaz)
Kemikler (player_model.gd ile aynı): 18/19/20 sol parmak kökü, parmak ortası, başparmak; 21/22/23 sağ."""
import sys,os; import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import dpm
D=sys.argv[1]
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def nz(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def don(p,c,ax,a):
    """p noktalarını c'den geçen ax çevresinde a (köşe başına) kadar döndürür"""
    ax=nz(ax); q=p-c; ca,sa=np.cos(a)[:,None],np.sin(a)[:,None]; return c+q*ca+np.cross(ax[None],q)*sa+ax[None]*(q@ax)[:,None]*(1-ca)
def weld(P):
    _,i=np.unique(np.round(P,5),axis=0,return_inverse=True); return i.reshape(-1)
def bilesen(g,I):
    p=np.arange(g.max()+1)
    def f(x):
        while p[x]!=x: p[x]=p[p[x]]; x=p[x]
        return x
    for a,b,c in g[I]:
        a,b,c=f(a),f(b),f(c); p[b]=a; p[f(c)]=f(a)
    return np.array([f(x) for x in range(len(p))])
KES=.074      # parmak uçlarından bu yüksekliğe kadar parmaklar ayrı parçalar
UZ=[(.047,.026),(.052,.030),(.048,.029),(.037,.021)]      # kök-orta, orta-uç eklem araları (m)
def tarif(m,sg):
    """eklemler: ayrıntılı ağdan ölçülür. sg: +1 sol, -1 sağ (x aynalı)"""
    P=m['R'][:,:3].astype(float)*[sg,1,1]; g=weld(P); hh=(P[:,0]>.05)&(m['B'][:,0]==(8 if sg>0 else 11)); h=hh&(P[:,1]<P[hh][:,1].min()+KES); I=m['I'][h[m['I']].all(1)]; c=bilesen(g,I)[g]; r=[]
    for k in np.unique(c[np.unique(I)]):
        v=np.where((c==k)&h)[0]
        if len(v)>30: r.append(v)
    r.sort(key=lambda v:-P[v][:,2].mean()); assert len(r)==4,(len(r),[len(v) for v in r]); F=[]
    for v,(l1,l2) in zip(r,UZ):
        q=P[v]; q0=q.mean(0); a=np.linalg.svd(q-q0,full_matrices=False)[2][0]; a=a if a[1]<0 else -a; s=(q-q0)@a; uc=s.max()
        mer=lambda t:q[np.abs(s-t)<.005].mean(0) if (np.abs(s-t)<.005).sum()>4 else q0+a*t
        dip=uc-.025; pip=dip-l2; Pd,Pp=mer(dip),mer(pip); yon=nz(Pd-Pp)*.35+a*.65; Pm=Pp-nz(yon)*l1; F.append(dict(m=Pm,p=Pp,d=Pd,u=q0+a*uc,a=nz(Pp-Pm)))
    # başparmak
    h=(P[:,0]>.05)&(P[:,1]<.90)&(m['B'][:,0]==(8 if sg>0 else 11)); q=P[h]; t=q[np.argsort(-(q[:,2]*.9-q[:,1]*.15))[:12]].mean(0)
    w=np.linalg.norm(q-t,axis=1); yk=q[w<.030]; a=np.linalg.svd(yk-yk.mean(0),full_matrices=False)[2][0]; a=a if a@(t-yk.mean(0))>0 else -a
    return F,dict(u=t,a=a,c=t-a*.098,m=t-a*.056,i=t-a*.028)
def uygula(m,F,B,sg):
    P=m['R'][:,:3].astype(float)*[sg,1,1]; P0=P.copy(); hb=8 if sg>0 else 11; W=np.where(m['B']==hb,m['W'],0).sum(1); el=W>.02
    M=np.array([f['m'] for f in F]); hat=nz(M[0]-M[3])                              # serçeden işarete kök çizgisi
    L=np.array([f['u']-f['m'] for f in F]); ln=np.linalg.norm(L,axis=1); A=nz(L)
    s=np.einsum('vfk,fk->vf',P[:,None]-M[None],A); yan=np.linalg.norm(P[:,None]-M[None]-s[...,None]*A[None],axis=2); sec=np.argmin(yan+.02*np.clip(-s,0,1),1)
    g=weld(P); hh=(P[:,0]>.05)&(m['B'][:,0]==hb); h=hh&(P[:,1]<P[hh][:,1].min()+KES); I=m['I'][h[m['I']].all(1)]; c=bilesen(g,I)[g]
    for k in np.unique(c[np.unique(I)]):
        v=(c==k)&h; q=P[v].mean(0); d=np.linalg.norm(np.cross(q-M,A),axis=1); sec[v]=np.argmin(d)
    s=s[np.arange(len(P)),sec]; yn=yan[np.arange(len(P)),sec]
    bas=ss(.034,.020,np.linalg.norm(np.cross(P-B['c'],B['a']),axis=1))*ss(.018,.045,(P-B['c'])@B['a'])       # başparmak bölgesi
    bas*=ss(.018,.030,yn+.02*ss(.02,-.02,s)); par=el*(1-ss(.0,.5,bas))
    n0=nz(np.cross(hat,A[1])); n0=n0 if n0[0]>0 else -n0                                # elin sırtı (dışa)
    or_=nz(A.mean(0)); Q=P.copy(); w1=np.zeros(len(P)); w2=np.zeros(len(P)); yeniP=[]
    for i,f in enumerate(F):
        v=np.where((sec==i)&(par>0))[0]; sv=s[v]; sp=(f['p']-f['m'])@A[i]; sd=(f['d']-f['m'])@A[i]
        a1=ss(-.004,.022,sv)*par[v]; a2=ss(sp-.008,sp+.008,sv)*par[v]; a3=ss(sd-.006,sd+.006,sv)*par[v]
        eks=nz(np.cross(n0,A[i])); t=don(f['u'][None],f['p'],eks,np.array([.3]))[0]-f['u']; eks=eks if t@n0<0 else -eks      # avuca doğru kıvrım
        k=i-1; c1,c2,c3=np.radians([5+2*i,19+3*i,12+i])
        q=don(Q[v],f['d'],eks,c3*a3); q=don(q,f['p'],eks,c2*a2); q=don(q,f['m'],eks,c1*a1)
        # yana açıklık kapanır: parmaklar orta parmağa yaklaşır
        duz=A[i]-n0*(A[i]@n0); hed=A[1]-n0*(A[1]@n0); ac=np.arctan2(np.cross(nz(duz),nz(hed))@n0,nz(duz)@nz(hed)); ac-=np.radians([-1.5,0,1.5,3.0][i])*1.; q=don(q,f['m'],n0,ac*a1)
        Q[v]=q; w1[v]=a1; w2[v]=a2; e=lambda x:don(don(x[None],f['m'],eks,np.array([c1]))[0][None],f['m'],n0,np.array([ac]))[0]; yeniP.append(e(f['p']))
    # başparmak: avuca yaklaşır, uç boğumu hafif bükülür
    v=np.where(el&(bas>0))[0]; sv=(P[v]-B['c'])@B['a']; b=bas[v]; eks=nz(np.cross(B['a'],or_)); q=Q[v]
    ek2=nz(np.cross(B['a'],nz(F[1]['p']-B['m']))); q=don(q,B['i'],ek2,np.radians(16)*ss(.062,.076,sv)*b); q=don(q,B['c'],eks,np.radians(17)*ss(.0,.05,sv)*b); Q[v]=q; wt=np.zeros(len(P)); wt[v]=ss(.028,.050,sv)*b
    # ağırlıklar
    K=(18,19,20) if sg>0 else (21,22,23); n=len(P); Wm=np.zeros((n,24)); np.put_along_axis(Wm,m['B'].astype(int),0,1); 
    for j in range(4): np.add.at(Wm,(np.arange(n),m['B'][:,j].astype(int)),m['W'][:,j])
    H=Wm[:,hb].copy(); w1=np.clip(w1*(1-wt),0,1); Wm[:,hb]=H*(1-w1-wt*(1-w1)); Wm[:,K[0]]=H*w1*(1-w2); Wm[:,K[1]]=H*w1*w2; Wm[:,K[2]]=H*wt*(1-w1)
    o=np.argsort(-Wm,1)[:,:4]; w=np.take_along_axis(Wm,o,1); w/=w.sum(1,keepdims=True); de=np.abs(Q-P0).max(1)>1e-6; ch=el&(de|(w1>0)|(wt>0)); m['B'][ch]=o[ch]; m['W'][ch]=w[ch]
    dl=(Q-P0)*[sg,1,1]; m['P']=(m['P']+dl).astype('f4'); m['R'][:,:3]+=dl.astype('f4')
    # normaller
    X=m['P'].astype(float); g=weld(X); I=m['I']; fn=-np.cross(X[I[:,1]]-X[I[:,0]],X[I[:,2]]-X[I[:,0]]); N=np.zeros((g.max()+1,3))
    for j in range(3): np.add.at(N,g[I[:,j]],fn)
    N=nz(N)[g]; k=(ss(.0,.0015,np.abs(Q-P0).max(1))*el)[:,None]; m['N']=nz(m['N']*(1-k)+N*k).astype('f4')
    yp=np.array(yeniP); return dict(m=M.mean(0),me=hat,p=yp.mean(0),pe=nz(yp[0]-yp[3]),b=B['c'],be=eks)
if __name__=='__main__':
    T=[]
    for v in range(6):
        a=dpm.read(f'{D}/body_{v}_0.bin'); b=dpm.read(f'{D}/body_{v}_1.bin')
        for sg in (1,-1):
            F,B=tarif(a if v>=0 else b,sg)
            for m in (a,b): T.append(uygula(m,F,B,sg))
        dpm.write(f'{D}/body_{v}_0.bin',a); dpm.write(f'{D}/body_{v}_1.bin',b)
    for k in ('m','me','p','pe','b','be'):
        X=np.array([t[k] for t in T]); print(k,X.mean(0).round(4),'sapma',X.std(0).round(4))
