"""3.38: gövdenin insan ölçüsüne getirilmesi (son adım; _dump_players.gd ile .res'ten çıkarılan ağlar üstünde çalışır).
Ölçüler 1,80 m atletik erkek: önkol ~28 cm, bilek ~17 cm, diz ~39 cm, omuz çizgisi boyundan omuz başına ~25 derece iner.
CUSTOM0 (dinlenme konumu) değişmez: forma bölgeleri ve numara aynı yere düşer. Kullanım: python3 beden.py <giriş> <çıkış>"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dpm

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def weld(P):
    _, i = np.unique(np.round(P * 1e5).astype(np.int64), axis=0, return_inverse=True); return i.reshape(-1)
def normals(P, I, g):
    n = np.zeros((g.max() + 1, 3)); f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    for k in range(3): np.add.at(n, g[I[:, k]], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
def cevre(q):
    """yatay kesitin dış çevresi (m)"""
    q = q[np.lexsort((q[:, 1], q[:, 0]))]
    def h(Q):
        r = []
        for p in Q:
            while len(r) > 1 and (r[-1][0]-r[-2][0])*(p[1]-r[-2][1])-(r[-1][1]-r[-2][1])*(p[0]-r[-2][0]) <= 0: r.pop()
            r.append(p)
        return r
    H = np.array(h(list(q))[:-1] + h(list(q[::-1]))[:-1]); return np.linalg.norm(H - np.roll(H, 1, 0), axis=1).sum()

def kesit(P, T, y):
    """üçgen ağının yatay y düzlemiyle kesişim noktaları (x, z)"""
    A = P[T]; o = []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        a, b = A[:, i], A[:, j]; s = (a[:, 1] - y) * (b[:, 1] - y) < 0; t = (y - a[s, 1]) / (b[s, 1] - a[s, 1]); o.append(a[s][:, [0, 2]] + (b[s] - a[s])[:, [0, 2]] * t[:, None])
    return np.concatenate(o)

# hedef çevre (m), dinlenme yüksekliğine göre
KOL = ([.93, .97, 1.02, 1.08, 1.12, 1.16, 1.20, 1.24], [.172, .180, .218, .262, .282, .280, .272, .300])
BACAK = ([.12, .16, .22, .30, .36, .41, .46, .52, .56, .60], [.235, .240, .285, .355, .385, .385, .365, .385, .425, .50])

def boyun(R):
    """Boyun incelmesi: yalnız dinlenme konumuna bağlı, bu yüzden kafa ağları (yuz/kafa.py) ve gövde dikişte aynı yere kayar."""
    x, y, z = R.T; f = np.interp(y, [1.47, 1.50, 1.53, 1.55, 1.575, 1.60, 1.615], [0, .05, .10, .125, .10, .045, 0]) * (1 - ss(.055, .085, z) * ss(1.54, 1.56, y)) * (np.abs(x) < .115)
    return np.stack([-x * f, omuz_y(R) * (ss(1.552, 1.535, y) + ss(.066, .080, np.abs(x)) * (1 - ss(1.552, 1.535, y))), -(z - .03) * f * .35], 1)

def omuz_y(R):
    """omuz çizgisi: boyun yanı hafif yükselir, omuz başı iner (askı gibi düz omuz yerine)"""
    x, y, z = R.T; ax = np.abs(x); return -.040 * ss(.085, .185, ax) * ss(1.32, 1.50, y) + .009 * np.exp(-((ax - .083) / .026) ** 2) * ss(1.45, 1.53, y) * ss(-.075, -.03, z) * ss(.085, .035, z)

def uzuv(ref, kol, sd):
    """Eksen ve çarpan haritası: deri kesitlerinden (ayrıntılı ağ)"""
    pt = np.rint(ref['C'][:, 0] * 16); w = ref['C'][:, 1 if kol else 3]; P = ref['P']
    s = (pt == 0) & (w > .5) & (np.sign(P[:, 0]) == sd); T = ref['I'][s[ref['I']].all(1)]; H = KOL if kol else BACAK
    ys = np.linspace(H[0][0], H[0][-1], 24); ax = []; k = []; son = 1.
    for y in ys:
        q = kesit(P, T, y)
        if len(q) < 8: ax.append(ax[-1] if ax else (0, 0)); k.append(k[-1] if k else 1); continue
        ax.append(((q[:, 0].max() + q[:, 0].min()) / 2, (q[:, 1].max() + q[:, 1].min()) / 2)); k.append(np.interp(y, *H) / cevre(q))
    ax = np.array(ax); k = np.clip(np.array(k), .97 if kol else 1., 1.30)
    f = np.array([1, 2, 3, 2, 1.]); f /= f.sum(); y_ = lambda a: np.convolve(np.pad(a, 2, 'edge'), f, 'valid')
    return ys, y_(ax[:, 0]), y_(ax[:, 1]), y_(k)

def bicim(m, ref):
    P = m['P'].astype(float); R = m['R'][:, :3].astype(float); pt = np.rint(m['C'][:, 0] * 16); arm, head, leg = (m['C'][:, k] for k in (1, 2, 3)); Q = P.copy()
    deri = pt == 0; kum = np.isin(pt, (1, 2, 5)); x, y, z = R.T; ax = np.abs(x); sx = np.sign(x)
    # --- uzuvlar: kesit çevresi hedefe
    for kol in (True, False):
        for sd in (1, -1):
            ys, cx, cz, k = uzuv(ref, kol, sd); w = arm if kol else leg
            s = deri & (w > .3) & (sx == sd) & (y < 1.4 if kol else y < .72)
            yy = y[s]; X = np.interp(yy, ys, cx); Z = np.interp(yy, ys, cz); K = np.interp(yy, ys, k)
            if kol: K = 1 + (K - 1) * ss(1.265, 1.215, yy); K = np.where(yy < ys[0], 1 + (K - 1) * ss(.86, .93, yy) + .05 * ss(.95, .90, yy), K)      # el bir tık büyür
            else: K = 1 + (K - 1) * ss(.09, .13, yy) * ss(.575, .53, yy)
            dx, dz = P[s, 0] - X, P[s, 2] - Z
            kz = np.where((dz < 0) & (not kol), 1 + (K - 1) * 1.35, 1 + (K - 1) * (1.0 if kol else .7))      # baldır arkaya doğru dolar
            Q[s, 0] = X + dx * K; Q[s, 2] = Z + dz * kz
    # --- omuz çizgisi ve boyun
    b = deri & (arm < .5) & (y > 1.30); Q[b] += boyun(R[b]); b = kum | (deri & (arm >= .5) & (y > 1.30)); Q[b, 1] += omuz_y(R[b])
    # omuz başı ve kol üstü: balon değil, kola oturan kumaş
    c = kum & (ax > .13) & (y > 1.2); d = ss(1.24, 1.40, y) * ss(.13, .19, ax); Q[c, 0] -= (sx * .010 * d)[c]
    # --- yaka boyna oturur, ön yaka yükselir
    dx, dz = R[:, 0], R[:, 2] - .018; r = np.hypot(dx, dz) + 1e-6; on = ss(.0, .06, dz); yk = ss(.128, .088, r) * ss(1.43, 1.47, y) * kum
    # sırt yakası zaten boyna değiyor (r ~ .06): yalnız dışarıda kalan yerler daralır
    pay = np.clip(r - .066, 0, .017) * yk * .75
    Q[:, 0] -= dx / r * pay; Q[:, 2] -= dz / r * pay; Q[:, 1] += .013 * on * yk
    # --- göğüs ve sırt: düz boru yerine göğüs kasları, bele doğru daralan gövde
    g = kum & (pt != 2) & (arm < .5)
    gog = np.exp(-((ax - .075) / .050) ** 2 - ((y - 1.345) / .060) ** 2) * ss(.03, .09, z); Q[g, 2] += (.010 * gog)[g]
    ara = np.exp(-(ax / .018) ** 2 - ((y - 1.33) / .07) ** 2) * ss(.03, .09, z); Q[g, 2] -= (.004 * ara)[g]
    kur = np.exp(-((ax - .085) / .045) ** 2 - ((y - 1.36) / .075) ** 2) * ss(-.03, -.08, z); Q[g, 2] -= (.008 * kur)[g]
    bel = np.exp(-((y - 1.09) / .10) ** 2); Q[g, 0] *= (1 - .035 * bel)[g]
    lat = np.exp(-((y - 1.30) / .08) ** 2) * ss(.10, .15, ax); Q[g, 0] += (sx * .006 * lat)[g]
    # --- normaller: parça parça; boyun halkasında eskisi (kafayla dikiş görünmesin)
    I = m['I']; N = m['N'].astype(float).copy(); gw = weld(P); pc = pt[I[:, 0]]
    for cs in ((0,), (1, 2), (3,), (5,)):
        t = np.isin(pc, cs)
        if not t.any(): continue
        n0 = normals(P, I[t], gw); n1 = normals(Q, I[t], gw); u = np.unique(I[t]); a, b = n0[gw[u]], n1[gw[u]]; s = np.sign((a * N[u]).sum(1, keepdims=True)); s[s == 0] = 1
        q = N[u] + (b - a) * s; hk = (cs == (0,)) * ss(1.525, 1.545, y[u]) * (ax[u] < .09); q = q * (1 - hk[:, None]) + N[u] * hk[:, None]
        N[u] = q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
    o = dict(m); o['P'] = Q; o['N'] = N; return o

def yaka(m, yol, ns):
    """Fitilli yaka bandı: formanın boyun açıklığını izleyen, tene oturan kapalı şerit. Eski koyu astarın ve açıklığın yerini alır."""
    pt = np.rint(m['C'][:, 0] * 16); I = m['I']; P = m['P'].astype(float)
    tut = ~((pt[I[:, 0]] == 5) & (m['R'][I][:, :, 1].mean(1) > 1.4)); I = I[tut]
    th = np.linspace(0, 2 * np.pi, ns, endpoint=False); r = np.interp(th, yol[0], yol[1], period=2 * np.pi); y = np.interp(th, yol[0], yol[2], period=2 * np.pi)
    dis = np.stack([np.cos(th), 0 * th, np.sin(th)], 1); C = dis * r[:, None] + np.array([0, 0, .018]) + np.stack([0 * y, y, 0 * y], 1)
    # ten yüzeyi: bandın içi boyna değer
    s = (pt == 0) & (P[:, 1] > 1.42) & (P[:, 1] < 1.62); K = yol[3]; Kn = yol[4]
    def ten(q):
        j = ((q[:, None] - K[None]) ** 2).sum(-1); i = np.argsort(j, 1)[:, :6]; w = 1 / (np.take_along_axis(j, i, 1) + 1e-6); w /= w.sum(1, keepdims=True); n = (Kn[i] * w[..., None]).sum(1); n /= np.linalg.norm(n, axis=1, keepdims=True); c = (K[i] * w[..., None]).sum(1); return q - n * ((q - c) * n).sum(1, keepdims=True), n
    tg = np.roll(C, -1, 0) - np.roll(C, 1, 0); tg /= np.linalg.norm(tg, axis=1, keepdims=True)
    _, n = ten(C); n[:] = (n + np.roll(n, 1, 0) + np.roll(n, -1, 0)) / 3; n /= np.linalg.norm(n, axis=1, keepdims=True)
    asagi = np.cross(tg, n); asagi *= np.sign((asagi * (dis * .6 - np.array([0, 1., 0]))).sum(1, keepdims=True)); asagi /= np.linalg.norm(asagi, axis=1, keepdims=True)
    kes = [(-.0085, .0014), (-.0082, .0048), (-.0050, .0066), (.0045, .0066), (.0095, .0042), (.0120, .0008)]      # (aşağı, dışarı) m
    sat = []
    for a, d in kes: b, _ = ten(C + asagi * a); sat.append(b + n * np.maximum(d, 0) - n * (d < 0) * .002 if a < 0 else (C + asagi * a) + n * d)
    Q = np.stack(sat, 1)                                            # ns x 6 x 3
    for _ in range(2): Q = (np.roll(Q, 1, 0) + Q * 2 + np.roll(Q, -1, 0)) / 4
    k = len(kes); V = Q.reshape(-1, 3); i = np.arange(ns)[:, None] * k + np.arange(k - 1); j = np.roll(np.arange(ns), -1)[:, None] * k + np.arange(k - 1)
    F = np.concatenate([np.stack([i, j, i + 1], -1).reshape(-1, 3), np.stack([i + 1, j, j + 1], -1).reshape(-1, 3)]); nn = normals(V, F, np.arange(len(V)))
    if (nn * np.repeat(n, k, 0)).sum() < 0: F = F[:, ::-1]; nn = -nn
    # Godot saat yönü: mevcut ağın yön kuralı
    fo = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); yon = np.sign((fo * m['N'][I[:, 0]]).sum())
    if yon < 0: F = F[:, ::-1]
    g = np.where((pt == 1) & (m['R'][:, 1] > 1.44) & (np.hypot(m['R'][:, 0], m['R'][:, 2] - .018) < .11))[0]; e = g[((V[:, None] - P[g][None]) ** 2).sum(-1).argmin(1)]
    o = {q: np.concatenate([a, a[e]]) for q, a in m.items() if q != 'I'}; N0 = len(P); o['P'][N0:] = V; o['N'][N0:] = nn
    ry = np.repeat(y, k); o['R'][N0:, 0] = np.repeat(dis[:, 0], k) * .0838 / .95; o['R'][N0:, 2] = np.repeat(dis[:, 2], k) * .0838 + .018; bk = np.clip(-np.repeat(dis[:, 2], k) * .0838 / .07, -1, 1); o['R'][N0:, 1] = 1.497 + .03 * bk + .004; o['R'][N0:, 3] = np.tile([.35, .8, .95, 1., .95, .7], ns)
    o['C'][N0:, 0] = 1 / 16.; o['C'][N0:, 1:] = 0
    o['I'] = np.concatenate([I, F + N0]); return o

def yaka_yolu(o):
    """ayrıntılı gövdede forma açıklığının yolu: açı → yarıçap, yükseklik; ve boyun derisi noktaları"""
    from collections import Counter
    pt = np.rint(o['C'][:, 0] * 16); P = o['P'].astype(float); I = o['I'][pt[o['I'][:, 0]] == 1]; g = weld(P); c = Counter(tuple(sorted((int(a), int(b)))) for t in I for a, b in ((g[t[0]], g[t[1]]), (g[t[1]], g[t[2]]), (g[t[2]], g[t[0]])))
    kn = np.unique([k for k, n in c.items() if n == 1]); u = np.zeros((g.max() + 1, 3)); u[g] = P; q = u[kn]; q = q[(q[:, 1] > 1.44) & (np.hypot(q[:, 0], q[:, 2] - .018) < .11)]
    th = np.arctan2(q[:, 2] - .018, q[:, 0]) % (2 * np.pi); r = np.hypot(q[:, 0], q[:, 2] - .018); i = np.argsort(th); gr = np.linspace(0, 2 * np.pi, 96, endpoint=False)
    f = lambda a: np.interp(gr, th[i], a[i], period=2 * np.pi); R, Y = f(r), f(q[:, 1]); R = (R + np.roll(np.interp((np.pi - gr) % (2 * np.pi), gr, R, period=2 * np.pi), 0)) / 2; Y = (Y + np.interp((np.pi - gr) % (2 * np.pi), gr, Y, period=2 * np.pi)) / 2
    for _ in range(14): R = (np.roll(R, 1) + 2 * R + np.roll(R, -1)) / 4; Y = (np.roll(Y, 1) + 2 * Y + np.roll(Y, -1)) / 4
    s = (pt == 0) & (P[:, 1] > 1.43) & (np.hypot(P[:, 0], P[:, 2] - .02) < .13); return gr, R, Y, P[s], o['N'][s].astype(float)

if __name__ == '__main__':
    a, b = sys.argv[1:3]; os.makedirs(b, exist_ok=True)
    for v in range(6):
        ref = dpm.read(f'{a}/body_{v}_0.bin')
        for l in (0, 1):
            m = dpm.read(f'{a}/body_{v}_{l}.bin'); o = bicim(m, ref); kay = np.linalg.norm(o['P'] - m['P'], axis=1).max()
            if l == 0: yol = yaka_yolu(o)
            o = yaka(o, yol, 64 if l == 0 else 24); dpm.write(f'{b}/body_{v}_{l}.bin', o); print(v, l, 'en çok kayma mm', round(kay * 1000, 1))
