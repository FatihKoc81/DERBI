"""3.31: futbolcu ağına gerçek kumaş kesimi (tek parça deri ağından bol forma, kol, şort) + köşe başına ortam kapanması.
Kullanım: python3 kit.py <giriş .bin klasörü> <çıkış klasörü> [ao ikili dosyası]
Giriş: scripts/_dump_players.gd ile .res'ten çıkarılan ağlar (kumaşsız 3.30 ağları). Yalnız numpy gerekir."""
import sys, os, subprocess, numpy as np, dpm

SHIRT_HEM = 0.865      # forma eteği
SHORT_HEM = 0.605      # şort paçası
SLEEVE = 1.235         # kol ağzı
NARROW = 0.026         # omuz daraltma (BONE_OFS üst kol x 0.205 → 0.179)
OMX = 0.205 - NARROW
AXZ = 0.025            # gövde ekseni z

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def dense(m):
    W = np.zeros((len(m['P']), 18)); r = np.arange(len(W))
    for k in range(4): np.add.at(W, (r, m['B'][:, k]), m['W'][:, k])
    return W / np.maximum(W.sum(1, keepdims=True), 1e-9)

def sub(a, sel_tri):
    I = a['I'][sel_tri]; u, inv = np.unique(I.reshape(-1), return_inverse=True)
    o = {k: v[u] for k, v in a.items() if k != 'I'}; o['I'] = inv.reshape(-1, 3); return o

def clip(a, s):
    """s>=0 tarafını tutar; kesilen üçgenleri böler. Yeni sınır köşeleri 'edge'=1."""
    I = a['I']; pos = s >= 0; cnt = pos[I].sum(1)
    keep = [I[cnt == 3]]; V = {k: [v] for k, v in a.items() if k != 'I'}; n = len(s); cache = {}
    new = []
    def cut(i, j):
        k = (min(i, j), max(i, j))
        if k not in cache: cache[k] = n + len(new); t = s[k[0]] / (s[k[0]] - s[k[1]]); new.append((k[0], k[1], t))
        return cache[k]
    tr = []
    for t in I[(cnt == 1) | (cnt == 2)]:
        c = pos[t]
        if c.sum() == 1:
            k = int(np.argmax(c)); A, B, C = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
            tr.append((A, cut(A, B), cut(A, C)))
        else:
            k = int(np.argmin(c)); A, B, C = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
            ab, ac = cut(A, B), cut(A, C); tr += [(ab, B, C), (ab, C, ac)]
    if tr: keep.append(np.array(tr))
    if new:
        nn = np.array(new); i = nn[:, 0].astype(int); j = nn[:, 1].astype(int); t = nn[:, 2]
        for k in V:
            v = a[k]; tt = t.reshape(-1, *([1] * (v.ndim - 1))); V[k].append(v[i] * (1 - tt) + v[j] * tt)
        V['edge'][1][:] = 1.0
    o = {k: np.concatenate(v) for k, v in V.items()}; o['I'] = np.concatenate(keep)
    return sub(o, np.ones(len(o['I']), bool))

def merge(ps):
    o = {}; off = 0; I = []
    for p in ps: I.append(p['I'] + off); off += len(p['P'])
    for k in ps[0]:
        if k != 'I': o[k] = np.concatenate([p[k] for p in ps])
    o['I'] = np.concatenate(I); return o

def weld(P):
    _, inv = np.unique(np.round(P * 1e5).astype(np.int64), axis=0, return_inverse=True); return inv.reshape(-1)

def normals(a, flip=1.0):
    g = weld(a['P']); P = a['P']; I = a['I']
    fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]) * flip
    n = np.zeros((g.max() + 1, 3))
    for k in range(3): np.add.at(n, g[I[:, k]], fn)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); return n[g]

def smooth(a, it, lam=0.5, hold=None, mu=0.0):
    g = weld(a['P']); m = g.max() + 1; I = g[a['I']]
    E = np.unique(np.sort(np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]), 1), axis=0)
    X = np.zeros((m, 3)); X[g] = a['P']; h = np.zeros(m)
    if hold is not None: h[g] = hold
    deg = np.bincount(E.reshape(-1), minlength=m)[:, None]
    for _ in range(it):
        S = np.zeros_like(X); np.add.at(S, E[:, 0], X[E[:, 1]]); np.add.at(S, E[:, 1], X[E[:, 0]])
        X += (S / np.maximum(deg, 1) - X) * lam * (1 - h)[:, None]
        if mu:      # hacim koruyan (Taubin) düzeltme: omuz çökmez
            S = np.zeros_like(X); np.add.at(S, E[:, 0], X[E[:, 1]]); np.add.at(S, E[:, 1], X[E[:, 0]])
            X -= (S / np.maximum(deg, 1) - X) * mu * (1 - h)[:, None]
    a['P'] = X[g]

NT, NY = 48, 72
class Polar:
    """Eksen etrafında yarıçap haritası: vücut yüzeyinden, sonra kumaş gibi aşağı sarkıtılır."""
    def __init__(s, P, axis, y0, y1):
        s.axis, s.y0, s.y1 = axis, y0, y1
        th, y, r = s.co(P); R = np.zeros((NY, NT))
        yi = np.clip(((y - y0) / (y1 - y0) * (NY - 1)).round().astype(int), 0, NY - 1)
        ti = (th / (2 * np.pi) * NT).round().astype(int) % NT
        np.maximum.at(R, (yi, ti), r)
        for _ in range(60):      # boş hücreleri komşulardan doldur
            z = R == 0
            if not z.any(): break
            acc = np.zeros_like(R); c = np.zeros_like(R)
            for d, ax in ((1, 1), (-1, 1), (1, 0), (-1, 0)):
                q = np.roll(R, d, ax)
                if ax == 0: q[0 if d == 1 else -1] = 0
                acc += q; c += q > 0
            R = np.where(z & (c > 0), acc / np.maximum(c, 1), R)
        s.R = R
    def co(s, P):
        ax = s.axis(P[:, 1]); x = P[:, 0] - ax[0]; z = P[:, 2] - ax[1]
        return np.arctan2(z, x) % (2 * np.pi), P[:, 1], np.hypot(x, z)
    def hang(s, ease, fall, top):
        """ease(y): vücuttan pay; fall: metre başına içe toplanma; top: sarkmanın başladığı yükseklik."""
        ys = np.linspace(s.y0, s.y1, NY); dy = ys[1] - ys[0]; Rb = s.blur(s.R, 1, 1)
        C = Rb + ease(ys)[:, None]
        for i in range(NY - 2, -1, -1):
            if ys[i] < top: C[i] = np.maximum(C[i], C[i + 1] - fall * dy)
        C = s.blur(C, 2.2, 2.0); C = np.maximum(C, Rb + 0.55 * ease(ys)[:, None]); s.C = s.blur(C, 1, 1); return s
    @staticmethod
    def blur(R, st, sy):
        for ax, sg in ((1, st), (0, sy)):
            k = int(np.ceil(sg * 2.5)); w = np.exp(-0.5 * (np.arange(-k, k + 1) / sg) ** 2); w /= w.sum(); o = np.zeros_like(R)
            Q = np.pad(R, ((k, k), (0, 0)), 'edge') if ax == 0 else R
            for d, ww in zip(range(-k, k + 1), w):
                o += ww * (np.roll(R, d, 1) if ax == 1 else Q[k + d:k + d + len(R)])
            R = o
        return R
    def at(s, th, y):
        t = th / (2 * np.pi) * NT; u = np.clip((y - s.y0) / (s.y1 - s.y0) * (NY - 1), 0, NY - 1.001)
        i = u.astype(int); j = np.floor(t).astype(int); fu = u - i; ft = t - j; C = s.C
        return (C[i, j % NT] * (1 - ft) + C[i, (j + 1) % NT] * ft) * (1 - fu) + (C[i + 1, j % NT] * (1 - ft) + C[i + 1, (j + 1) % NT] * ft) * fu
    def apply(s, P, w, folds=0.0, nf=5, ph=0.0, hem=0.0, span=0.2):
        th, y, r = s.co(P); R = s.at(th, y)
        ramp = ss(hem + span, hem, y)
        R = R + folds * ramp * (np.sin(nf * th + ph) * 0.6 + np.sin((nf * 2 - 1) * th + 1.7 + ph) * 0.4)
        ax = s.axis(y); k = (R / np.maximum(r, 1e-4) - 1) * w + 1
        Q = P.copy(); Q[:, 0] = ax[0] + (P[:, 0] - ax[0]) * k; Q[:, 2] = ax[1] + (P[:, 2] - ax[1]) * k; return Q

def lining(a, axis, up, inset, code, taper):
    """Etek/kol ağzı iç astarı: sınır kenarlarından içeri-yukarı kıvrılan şerit (arka yüz boşluk görünmesin)."""
    I = a['I']; g = weld(a['P']); E = {}
    for t in I:
        for i, j in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            if a['edge'][i] > .5 and a['edge'][j] > .5: E.setdefault((min(g[i], g[j]), max(g[i], g[j])), []).append((i, j))
    ed = np.array([v[0] for v in E.values() if len(v) == 1])
    if len(ed) == 0: return None
    n = len(ed); o = {k: np.concatenate([v[ed[:, 0]], v[ed[:, 1]], v[ed[:, 0]], v[ed[:, 1]]]) for k, v in a.items() if k != 'I'}
    P = o['P']; ax = axis(P[:, 1]); d = np.stack([P[:, 0] - ax[0], np.zeros(len(P)), P[:, 2] - ax[1]], 1)
    r = np.linalg.norm(d, axis=1, keepdims=True); inn = np.arange(4 * n) >= 2 * n
    P[inn] += (-d / np.maximum(r, 1e-6) * inset + np.array(up))[inn]
    i = np.arange(n); o['I'] = np.concatenate([np.stack([i, i + n, i + 3 * n], 1), np.stack([i, i + 3 * n, i + 2 * n], 1)])[:, ::-1]
    # yön: içeri (eksene) baksın
    fn = np.cross(P[o['I'][:, 1]] - P[o['I'][:, 0]], P[o['I'][:, 2]] - P[o['I'][:, 0]]); c = P[o['I']].mean(1); ax = axis(c[:, 1])
    out = (fn[:, 0] * (c[:, 0] - ax[0]) + fn[:, 2] * (c[:, 2] - ax[1])) * taper > 0
    o['I'][out] = o['I'][out][:, ::-1]; o['part'][:] = code; o['edge'][:] = 0; return o

def build(src0, src1, lod, aobin, tmp):
    m0 = {k: v.astype(float) if k not in ('I', 'B') else v for k, v in src0.items()}
    def prep(m):
        a = {'P': m['R'][:, :3].astype(float).copy(), 'UV': m['UV'].astype(float), 'W': dense(m), 'part': np.rint(m['C'][:, 0] * 16).astype(float),
             'edge': np.zeros(len(m['P'])), 'I': m['I'][:, ::-1].astype(np.int64)}
        arm = a['W'][:, 6:12].sum(1); P = a['P']; sx = np.sign(P[:, 0])
        sh = np.maximum(arm, ss(1.2, 1.42, P[:, 1]) * ss(0.09, 0.2, np.abs(P[:, 0])) * (P[:, 1] < 1.56) * (a['W'][:, 5] < .5))
        P[:, 0] -= sx * NARROW * sh
        # omuz başını yatayla (dik yamaç gibi inen omuz yerine köşeli atletik omuz)
        hd = a['W'][:, 5]; ax = np.abs(P[:, 0])
        P[:, 1] += 0.002 * ss(0.12, 0.17, ax) * ss(1.40, 1.47, P[:, 1]) * (P[:, 1] < 1.56) * (hd < .5)
        # 3.33 atletik gövde: telefon görüntüsünde gövde fıçı, boyun kısa duruyordu. Gövde %6 dar, %11 ince; kollar %10 ince; boyun yanı (trapez) 14 mm alçak
        lg = a['W'][:, 12:18].sum(1); tr = np.clip(1 - arm - hd - lg, 0, 1) * ss(1.53, 1.40, P[:, 1]) * ss(0.92, 1.02, P[:, 1])
        P[:, 0] *= 1 - 0.06 * tr; P[:, 2] = AXZ + (P[:, 2] - AXZ) * (1 - 0.11 * tr)
        P[:, 1] -= 0.014 * ss(0.052, 0.085, ax) * ss(0.175, 0.12, ax) * ss(1.42, 1.48, P[:, 1]) * ss(1.60, 1.53, P[:, 1]) * (hd < .5)
        ka = 0.10 * arm * ss(0.98, 1.06, P[:, 1]); P[:, 0] -= sx * (np.abs(P[:, 0]) - OMX) * ka; P[:, 2] *= 1 - ka
        # deltoid ve üst kol incelt (balon omuz yerine atletik kol)
        k = arm * ss(1.2, 1.36, P[:, 1]) * 0.12; P[:, 0] -= sx * (np.abs(P[:, 0]) - OMX) * k; P[:, 2] -= (P[:, 2] - 0.0) * k * 0.6
        br = a['part'] == 13; P[br, 1] += 0.0042 * ss(0.045, 0.012, np.abs(P[br, 0])) - 0.0012 * ss(0.03, 0.055, np.abs(P[br, 0]))
        return a
    ref, a = prep(src0), prep(src1 if lod else src0)
    bod = sub(a, a['part'][a['I'][:, 0]] == 0); rest = sub(a, a['part'][a['I'][:, 0]] != 0)
    rb = sub(ref, ref['part'][ref['I'][:, 0]] == 0)
    def grp(b): W = b['W']; return W[:, 6:12].sum(1), W[:, 5], W[:, 12:18].sum(1)
    arm, head, leg = grp(rb); RP = rb['P']
    # --- haritalar (her iki ayrıntı düzeyi LOD0 vücudundan)
    tax = lambda y: (np.zeros_like(y), np.full_like(y, AXZ))
    T = Polar(RP[(arm < .5) & (head < .5) & (RP[:, 1] > .8) & (RP[:, 1] < 1.5)], tax, 0.8, 1.5)
    T.hang(lambda y: 0.010 + 0.006 * ss(1.25, 1.0, y) + 0.005 * ss(1.0, 0.86, y), 0.10, 1.34)
    S = {}; A = {}
    for sd in (1, -1):
        lx = lambda y, sd=sd: (sd * (0.093 + 0.02 * ss(0.9, 0.55, y)), 0.018 - 0.012 * ss(0.8, 0.5, y))
        q = (arm < .5) & (np.sign(RP[:, 0]) == sd) & (RP[:, 1] > .5) & (RP[:, 1] < .98)
        S[sd] = Polar(RP[q], lx, 0.5, 0.98).hang(lambda y: 0.012 + 0.012 * ss(0.84, 0.62, y), 0.0, 0.86)
        cx = lambda y, sd=sd: (np.full_like(y, sd * (OMX + 0.003)), np.interp(y, [1.0, 1.2, 1.45], [0.0, -0.012, -0.006]))
        q = (arm >= .5) & (np.sign(RP[:, 0]) == sd) & (RP[:, 1] > 1.12) & (RP[:, 1] < 1.44)
        A[sd] = Polar(RP[q], cx, 1.12, 1.44).hang(lambda y: 0.008 + 0.006 * ss(1.36, 1.24, y), 0.05, 1.37)
    arm, head, leg = grp(bod); P = bod['P']
    bod['s_arm'] = arm; bod['s_head'] = head; bod['id'] = weld(P).astype(float)
    # yaka alanı: >0 forma
    nr = np.hypot(P[:, 0] * 0.95, P[:, 2] - 0.018); back = np.clip(-(P[:, 2] - 0.018) / 0.07, -1, 1)
    yc = 1.497 + 0.03 * back; f = np.maximum((nr - 0.083) * 1.3, yc - P[:, 1]); f = np.minimum(f, (0.45 - head) * 0.12)
    bod['f'] = f
    isarm = bod['s_arm'][bod['I']].mean(1) >= .5
    armp, tor = sub(bod, isarm), sub(bod, ~isarm)
    parts = []
    # deri: baş+boyun, kollar, bacaklar
    q = clip(tor, -(tor['f']) + 0.022 * (tor['P'][:, 1] > 1.3)); q = sub(q, q['P'][q['I']][:, :, 1].mean(1) > 1.3); q['part'][:] = 0; parts.append(q)
    q = clip(armp, SLEEVE + 0.05 - armp['P'][:, 1]); q['part'][:] = 0; parts.append(q)
    q = clip(tor, SHORT_HEM + 0.06 - tor['P'][:, 1]); q['part'][:] = 0; parts.append(q)
    # forma gövdesi
    q = clip(clip(tor, tor['f']), None or 0 * 0.0 + clip(tor, tor['f'])['P'][:, 1] - SHIRT_HEM)
    N = normals(q); up = ss(1.34, 1.44, q['P'][:, 1]); near = ss(0.10, 0.15, np.hypot(q['P'][:, 0], q['P'][:, 2] - 0.02))
    Q = T.apply(q['P'], 1 - up, 0.011, 5, 0.6, SHIRT_HEM, 0.3)
    ea = np.clip(q['s_arm'], 0, 1)
    q['P'] = Q + N * (up * (0.007 + 0.006 * near) * (1 - ea * 0.3))[:, None]; q['part'][:] = 1; shirt = q
    # kollar
    q = clip(armp, armp['P'][:, 1] - SLEEVE); N = normals(q); P0 = q['P'].copy(); w = ss(1.44, 1.34, P0[:, 1]); Q = P0.copy()
    for sd in (1, -1):
        s = np.sign(P0[:, 0]) == sd; Q[s] = A[sd].apply(P0[s], w[s], 0.006, 3, 0.4 * sd, SLEEVE, 0.14)
    q['P'] = Q + N * ((1 - w) * 0.011)[:, None]; q['part'][:] = 2; slv = q
    j = merge([shirt, slv])
    # omuz dikişi: gövde ve kol aynı köşeleri paylaşır, farklı sarkan iki yüzey burada birleştirilir
    k = np.round(j['id'] * 1000).astype(np.int64); _, inv = np.unique(k, return_inverse=True); inv = inv.reshape(-1); cn = np.bincount(inv)
    both = np.zeros(len(cn)); np.maximum.at(both, inv, (j['part'] == 1) * 1.0); b2 = np.zeros(len(cn)); np.maximum.at(b2, inv, (j['part'] == 2) * 1.0); seam = ((both > 0) & (b2 > 0))[inv]
    for c in range(3): j['P'][:, c] = np.where(seam, (np.bincount(inv, j['P'][:, c]) / cn)[inv], j['P'][:, c])
    d = np.full(len(j['P']), 9.0); sp = j['P'][seam]
    for c0 in range(0, len(d), 2000): d[c0:c0 + 2000] = np.sqrt(((j['P'][c0:c0 + 2000, None] - sp[None, ::max(1, len(sp) // 120)]) ** 2).sum(-1)).min(1)
    smooth(j, 14 if lod == 0 else 3, 0.5, np.maximum(j['edge'], ss(0.03, 0.09, d)), 0.40)
    smooth(j, 3 if lod == 0 else 1, 0.5, j['edge'], 0.45); parts.append(j)
    # şort
    q = clip(tor, tor['P'][:, 1] - SHORT_HEM); q = clip(q, SHIRT_HEM + 0.06 - q['P'][:, 1]); P0 = q['P'].copy(); N = normals(q); Q = P0.copy()
    pel = ss(0.76, 0.86, P0[:, 1])
    for sd in (1, -1):
        s = np.sign(P0[:, 0]) == sd; Q[s] = S[sd].apply(P0[s], np.ones(s.sum()), 0.012, 4, 0.9 * sd, SHORT_HEM, 0.22)
        x = Q[s][:, 0] * sd; lim = 0.004 + 0.022 * ss(0.74, 0.62, P0[s][:, 1]) ; Qs = Q[s]; Qs[:, 0] = np.where(P0[s][:, 1] < .8, np.maximum(x, np.minimum(lim, np.abs(P0[s][:, 0]))), x) * sd; Q[s] = Qs
    q['P'] = Q * (1 - pel[:, None]) + (P0 + N * (0.010 - 0.007 * ss(0.84, 0.875, P0[:, 1]))[:, None]) * pel[:, None]; q['part'][:] = 3
    smooth(q, 4 if lod == 0 else 1, 0.5, q['edge']); shr = q; parts.append(q)
    # astarlar
    sg = lambda y: None
    l = lining(sub(shirt := j, (j['part'][j['I'][:, 0]] == 1) & (j['P'][j['I']][:, :, 1].mean(1) < 1.2)), tax, [0, 0.03, 0], 0.02, 5, 1); parts += [l] if l else []
    for sd in (1, -1):
        t = sub(j, (j['part'][j['I'][:, 0]] == 2) & (np.sign(j['P'][j['I'][:, 0], 0]) == sd)); l = lining(t, A[sd].axis, [0, 0.03, 0], 0.018, 5, 1); parts += [l] if l else []
        t = sub(shr, (np.sign(shr['P'][shr['I']][:, :, 0].mean(1)) == sd) & (shr['P'][shr['I']][:, :, 1].mean(1) < .75)); l = lining(t, S[sd].axis, [0, 0.035, 0], 0.022, 5, 1); parts += [l] if l else []
    # yaka astarı: boyna doğru iner
    t = sub(j, (j['part'][j['I'][:, 0]] == 1) & (j['P'][j['I']][:, :, 1].mean(1) > 1.4)); l = lining(t, tax, [0, -0.022, 0], 0.006, 5, 1); parts += [l] if l else []
    for r in (rest,): r['s_arm'] = np.zeros(len(r['P'])); r['s_head'] = np.zeros(len(r['P'])); r['f'] = np.zeros(len(r['P'])); r['id'] = np.zeros(len(r['P'])); parts.append(r)
    o = merge(parts); o['N'] = np.zeros_like(o['P'])
    for c in np.unique(o['part']):      # normaller parça parça (kol+gövde birlikte yumuşak)
        pass
    pc = o['part'][o['I'][:, 0]]
    for cs in ((0,), (1, 2), (3,), (5,), (6,), (7,), (13,), (14,), (15,)):
        s = np.isin(pc, cs)
        if not s.any(): continue
        u = np.unique(o['I'][s]); t = {'P': o['P'], 'I': o['I'][s]}; o['N'][u] = normals(t)[u]
    if (pc == 13).any() or (pc == 15).any():   # çift yüzlü kaş/kirpik: özgün normal
        s = (o['part'] == 13) | (o['part'] == 15); g = {tuple(np.round(p, 5)): n for p, n in zip(src0['R'][:, :3], src0['N'])}
    ao = np.ones(len(o['P']))
    if aobin:
        p = os.path.join(tmp, 'ao.bin'); grpc = np.zeros(len(o['P']), np.int32); arm = o['W'][:, 6:12].sum(1); L = o['W'][:, 12:15].sum(1); Rr = o['W'][:, 15:18].sum(1)
        grpc[(arm > .5) & (o['P'][:, 0] > 0)] = 1; grpc[(arm > .5) & (o['P'][:, 0] < 0)] = 2; low = o['P'][:, 1] < .72; grpc[low & (L > Rr)] = 3; grpc[low & (Rr >= L)] = 4
        with open(p, 'wb') as fh:
            np.array([len(o['P']), len(o['I'])], '<i4').tofile(fh); o['P'].astype('<f4').tofile(fh); o['N'].astype('<f4').tofile(fh); grpc.astype('<i4').tofile(fh); o['I'].astype('<i4').tofile(fh)
        subprocess.check_call([aobin, p, p + '.out']); ao = np.fromfile(p + '.out', '<f4').astype(float)
        g = weld(o['P']); k = np.stack([g, o['part'].astype(int)], 1); _, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.reshape(-1); c = np.bincount(inv); ao = (np.bincount(inv, ao) / c)[inv]
    W = o['W']      # kumaş diz/dirsek altına bağlanmaz: bacak kalkınca paça geriye, kol bükülünce kol ağzı dışarı fırlamasın
    cl = np.isin(o['part'], (1, 2, 3, 5))
    for a_, b_ in ((13, 12), (14, 12), (16, 15), (17, 15), (7, 6), (8, 6), (10, 9), (11, 9)): W[cl, b_] += W[cl, a_]; W[cl, a_] = 0
    B = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, B, 1); w /= w.sum(1, keepdims=True)
    arm, head, leg = W[:, 6:12].sum(1), W[:, 5], W[:, 12:18].sum(1)
    C = np.stack([o['part'] / 16.0, arm, head, leg], 1); R = np.concatenate([o['P'], ao[:, None]], 1)
    return dict(P=o['P'], N=o['N'], UV=o['UV'], C=C, B=B, W=w, R=R, I=o['I'][:, ::-1])

def crop(src, layers):
    """Kısa saç kabuğu: kafa derisinin saçlı bölümü katman katman (kürk yöntemi). COLOR = (parça 7, katman 0..1, t kenardan uzaklık, 1),
    UV = tepeden yayılan metre cinsinden düzlem (saç yönü tepe → uç), CUSTOM0 = dinlenme konumu + tepe payı."""
    P = src['R'][:, :3].astype(float); part = np.rint(src['C'][:, 0] * 16); a = {'P': P, 'W': dense(src), 'part': part.astype(float), 'edge': np.zeros(len(P)), 'I': src['I'][:, ::-1].astype(np.int64)}
    line = lambda p: np.where(1, (lambda ax, z: (lambda l, sd: l * (1 - sd) + 1.650 * sd)(1.612 + (1.730 + 0.013 * ss(0.018, 0.05, ax) - 1.612) * ss(0.035, 0.112, z), ss(0.045, 0.066, ax) * ss(0.03, 0.06, z) * (1 - ss(0.088, 0.098, z))))(np.abs(p[:, 0]), p[:, 2]), 0)
    h = P[:, 1] - line(P); ear = (np.abs(P[:, 0]) > 0.0745) & (P[:, 1] < 1.705) & (P[:, 2] > 0.012) & (P[:, 2] < 0.075); h[ear] = -0.01
    h[(a['W'][:, 5] < .5) | (part != 0)] = -0.02; q = sub(a, (part[a['I'][:, 0]] == 0) & (a['W'][:, 5][a['I']].min(1) > .5)); u = np.unique(a['I'][(part[a['I'][:, 0]] == 0) & (a['W'][:, 5][a['I']].min(1) > .5)]); q['h'] = h[u]
    q = clip(q, q['h'] + 0.002); N = normals(q); P = q['P']; t = np.clip(q['h'], 0, None)
    c = np.array([0, 1.692, 0.052]); d = P - c; d /= np.linalg.norm(d, axis=1, keepdims=True); pol = np.arccos(np.clip(d[:, 1] * .97 - d[:, 2] * .24, -1, 1)); az = np.arctan2(d[:, 0], d[:, 2] + 0.24)
    uv = np.stack([pol * np.sin(az), pol * np.cos(az)], 1) * 0.1; top = ss(1.70, 1.765, P[:, 1])
    ps = []
    for l in range(layers):
        k = (l + 1) / layers; ps.append(dict(P=P, N=N, UV=uv, W=q['W'], I=q['I'], C=np.stack([np.full(len(P), 7 / 16), np.full(len(P), k), ss(0, 0.03, t), np.ones(len(P))], 1), R=np.concatenate([P, top[:, None]], 1)))
    o = merge(ps); B = np.argsort(-o['W'], 1)[:, :4]; w = np.take_along_axis(o['W'], B, 1); w /= w.sum(1, keepdims=True); o['B'] = B; o['W'] = w; o['I'] = o['I'][:, ::-1]; return o

if __name__ == '__main__':
    src, dst = sys.argv[1:3]; aobin = sys.argv[3] if len(sys.argv) > 3 else None; os.makedirs(dst, exist_ok=True)
    only = os.environ.get('V'); vs = [int(only)] if only else range(6)
    for v in vs:
        m0, m1 = dpm.read(f'{src}/body_{v}_0.bin'), dpm.read(f'{src}/body_{v}_1.bin')
        for lod, n in ((0, 7), (1, 1)): r = crop(m0 if lod == 0 else m1, n); dpm.write(f'{dst}/crop_{v}_{lod}.bin', r); print('saç', v, lod, len(r['P']), len(r['I']))
        for lod in (0, 1):
            tmp = f'/tmp/kit{v}{lod}'; os.makedirs(tmp, exist_ok=True); r = build(m0, m1, lod, aobin, tmp); dpm.write(f'{dst}/body_{v}_{lod}.bin', r); print(v, lod, len(r['P']), len(r['I']), flush=True)
