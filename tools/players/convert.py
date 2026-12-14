import sys, numpy as np, mh
from mh import BM, BA, load, A

GB = ["root","hips","spine","chest","neck","head","uarm_l","farm_l","hand_l","uarm_r","farm_r","hand_r","thigh_l","shin_l","foot_l","thigh_r","shin_r","foot_r"]
GPAR = [-1,0,1,2,3,4,3,6,7,3,9,10,1,12,13,1,15,16]
# yeni oyun dinlenme ofsetleri (player_model.gd ile aynı tutulmalı)
GOFS = [(0,0,0),(0,1.02,0),(0,0.11,0),(0,0.19,0),(0,0.23,0),(0,0.09,0.01),
        (0.205,0.13,-0.01),(0,-0.27,0),(0,-0.26,0),(-0.205,0.13,-0.01),(0,-0.27,0),(0,-0.26,0),
        (0.095,-0.07,0),(0,-0.43,0),(0,-0.445,0),(-0.095,-0.07,0),(0,-0.43,0),(0,-0.445,0)]
GREST = []
for i in range(18):
    p = np.array(GOFS[i], float)
    if GPAR[i] >= 0: p = p + GREST[GPAR[i]]
    GREST.append(p)

def gbone(name):
    side = None
    if name.endswith('.L'): side = 'l'
    elif name.endswith('.R'): side = 'r'
    b = name.split('.')[0]
    if b in ('root','pelvis','spine05','spine04'): return 1
    if b in ('spine03','spine02'): return 2
    if b in ('spine01','clavicle','breast','shoulder01'): return 3
    if b in ('neck01','neck02','neck03'): return 4
    if b.startswith('upperarm'): return 6 if side == 'l' else 9
    if b.startswith('lowerarm'): return 7 if side == 'l' else 10
    if b in ('wrist',) or b.startswith('finger') or b.startswith('metacarpal'): return 8 if side == 'l' else 11
    if b.startswith('upperleg'): return 12 if side == 'l' else 15
    if b.startswith('lowerleg'): return 13 if side == 'l' else 16
    if b in ('foot',) or b.startswith('toe'): return 14 if side == 'l' else 17
    return 5   # kafa ve yüz kemikleri

MHB = [gbone(b['name']) for b in BM['bones']]

def base_weights():
    W = np.zeros((mh.NV, 18))
    off = BA['wOff']; wb = BA['wBone']; wv = BA['wVal']
    for v in range(mh.NV):
        for k in range(off[v], off[v+1]):
            W[v, MHB[wb[k]]] += wv[k]
    s = W.sum(1, keepdims=True); s[s == 0] = 1
    return W / s

BW = base_weights()

def rot_to(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    v = np.cross(a, b); c = np.dot(a, b)
    if np.linalg.norm(v) < 1e-9: return np.eye(3)
    vx = np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]])
    return np.eye(3) + vx + vx @ vx * (1 / (1 + c))

def bone_maps(pos):
    """Her oyun kemiği için MH (m, zemin 0) → oyun dinlenme dönüşümü: f(v) = M v + t (doğrusal olmayan gövde ayrı)."""
    J = mh.joints(pos)
    g = lambda k: (J[k] - np.array([0, mh.BASE[:,1].min(), 0])) * 0.1
    H = lambda b: g(b + '____head'); T = lambda b: g(b + '____tail')
    maps = {}
    hipMH = (H('upperleg01.L')[1] + H('upperleg01.R')[1]) / 2
    shMH = (H('upperarm01.L')[1] + H('upperarm01.R')[1]) / 2
    hipG = GREST[12][1]; shG = GREST[6][1]
    neckMH = H('neck01')[1]; neckG = GREST[4][1]
    def torso(v):
        y = v[:, 1].copy()
        out = y.copy()
        a = y <= hipMH; out[a] = hipG + (y[a] - hipMH)
        b = (y > hipMH) & (y <= shMH); out[b] = hipG + (y[b] - hipMH) * (shG - hipG) / (shMH - hipMH)
        c = (y > shMH) & (y <= neckMH); out[c] = shG + (y[c] - shMH) * (neckG - shG) / (neckMH - shMH)
        d = y > neckMH; out[d] = neckG + (y[d] - neckMH)
        r = v.copy(); r[:, 1] = out
        return r
    for i in (1, 2, 3, 4, 5):
        maps[i] = torso
    def seg(h0, h1, gi, gchild_dir, length):
        d = h1 - h0
        R = rot_to(d, gchild_dir)
        s = length / np.linalg.norm(d)
        dn = gchild_dir / np.linalg.norm(gchild_dir)
        S = np.eye(3) + (s - 1) * np.outer(dn, dn)
        M = S @ R
        return lambda v, M=M, h0=h0, gp=GREST[gi]: (v - h0) @ M.T + gp, M
    for sd, ua, fa, hd, th, sh, ft in (('L',6,7,8,12,13,14), ('R',9,10,11,15,16,17)):
        down = np.array([0, -1.0, 0])
        maps[ua], _ = seg(H('upperarm01.'+sd), H('lowerarm01.'+sd), ua, down, -GOFS[fa][1])
        maps[fa], Mf = seg(H('lowerarm01.'+sd), H('wrist.'+sd), fa, down, -GOFS[hd][1])
        w0 = H('wrist.'+sd)
        maps[hd] = lambda v, M=Mf, h0=w0, gp=GREST[hd]: (v - h0) @ M.T + gp
        maps[th], _ = seg(H('upperleg01.'+sd), H('lowerleg01.'+sd), th, down, -GOFS[sh][1])
        maps[sh], Ms = seg(H('lowerleg01.'+sd), H('foot.'+sd), sh, down, -GOFS[ft][1])
        f0 = H('foot.'+sd)
        # ayak: yalnız yer değiştirme (taban yere paralel kalsın)
        maps[ft] = lambda v, h0=f0, gp=GREST[ft]: (v - h0) + gp + np.array([0, 0.013, 0])
    maps[0] = maps[1]
    return maps

def repose(posm, W, maps):
    """posm: MH metre (zemin 0); W: (n,18)"""
    out = np.zeros_like(posm)
    for b in range(18):
        w = W[:, b]
        m = w > 1e-4
        if not m.any(): continue
        out[m] += maps[b](posm[m]) * w[m, None]
    return out

def to_m(pos):
    return (pos - np.array([0, mh.BASE[:,1].min(), 0])) * 0.1

def proxy(file, pos):
    m, a = load(A + file)
    n = m['vertexCount']
    refs = a['refs'].reshape(n, 3).astype(np.int64)
    wts = a['weights'].reshape(n, 3).astype(np.float64)
    ofs = a['offsets'].reshape(n, 3).astype(np.float64)
    sc = np.ones(3)
    if m.get('scale'):
        for ax, (v1, v2, den) in enumerate(m['scale']):
            sc[ax] = abs(mh.BASE[v1, ax] - mh.BASE[v2, ax]) and abs(pos[v1, ax] - pos[v2, ax]) / den
    p = (pos[refs] * wts[..., None]).sum(1) + ofs * sc
    W = (BW[refs] * np.abs(wts)[..., None]).sum(1)
    W /= W.sum(1, keepdims=True)
    fs = a['faceSizes'].astype(np.int64)
    return dict(pos=p, W=W, fs=fs, fv=a['faceVerts'].astype(np.int64), fu=a['faceUVs'].astype(np.int64), uv=a['uvs'].reshape(-1, 2).astype(np.float64), refs=refs, wts=wts)

def tris(fs, fv, fu):
    T = []; U = []
    k = 0
    for s in fs:
        for j in range(1, s - 1):
            T.append((fv[k], fv[k+j], fv[k+j+1])); U.append((fu[k], fu[k+j], fu[k+j+1]))
        k += s
    return np.array(T), np.array(U)
