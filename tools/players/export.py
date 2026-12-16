import sys, os, struct, numpy as np, mh, convert as c

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)

VARIANTS = [
    # eth (cauc, afr, asian), muscle, weight, head targets
    ((1.0, 0.0, 0.0), 0.68, 0.42, {'head/head-square': 0.4}),
    ((0.85, 0.0, 0.15), 0.58, 0.5, {'head/head-oval': 0.5, 'head/head-fat-incr': 0.2}),
    ((0.6, 0.25, 0.15), 0.72, 0.45, {'head/head-rectangular': 0.4}),
    ((0.1, 0.9, 0.0), 0.72, 0.42, {'head/head-round': 0.3}),
    ((0.25, 0.75, 0.0), 0.62, 0.55, {'head/head-square': 0.5, 'head/head-scale-horiz-incr': 0.2}),
    ((0.15, 0.0, 0.85), 0.58, 0.4, {'head/head-oval': 0.4}),
]
# 3.1.0: profesyonel futbolcu yapısı (tüm varyantlar) — kaslı omuz/kol/bacak, kalın ve kısa boyun, dar kalça
ATHLETE = {
    'torso/torso-muscle-pectoral-incr': 0.45, 'torso/torso-muscle-dorsi-incr': 0.55, 'torso/torso-vshape-incr': 0.35,
    'neck/neck-scale-horiz-incr': 0.55, 'neck/neck-scale-depth-incr': 0.45, 'neck/neck-scale-vert-decr': 0.25,
    'hip/hip-scale-horiz-decr': 0.25, 'stomach/stomach-tone-incr': 0.6,
    **{f'armslegs/{sd}-{k}': w for sd in ('l', 'r') for k, w in (
        ('upperarm-muscle-incr', 0.6), ('upperarm-shoulder-muscle-incr', 0.7), ('lowerarm-muscle-incr', 0.5),
        ('upperleg-muscle-incr', 0.6), ('lowerleg-muscle-incr', 0.55))},
}
# 3.1.0: yetişkin erkek yüzü (eski yüzler genç/yumuşak duruyordu) — belirgin çene ve elmacık, alçak kaş, ince dudak
MALE_FACE = {
    'head/head-age-incr': 0.3, 'chin/chin-width-incr': 0.4, 'chin/chin-bones-incr': 0.45, 'chin/chin-prominent-incr': 0.3,
    'chin/chin-height-incr': 0.15, 'forehead/forehead-trans-forward': 0.25, 'eyebrows/eyebrows-trans-down': 0.35,
    'eyebrows/eyebrows-angle-down': 0.25, 'mouth/mouth-upperlip-volume-decr': 0.35, 'mouth/mouth-lowerlip-volume-decr': 0.25,
    'nose/nose-volume-incr': 0.2, 'nose/nose-scale-vert-incr': 0.15,
    'eyes/l-eye-scale-decr': 0.15, 'eyes/r-eye-scale-decr': 0.15, 'eyes/l-eye-height2-decr': 0.2, 'eyes/r-eye-height2-decr': 0.2,
    'cheek/l-cheek-bones-incr': 0.35, 'cheek/r-cheek-bones-incr': 0.35, 'cheek/l-cheek-volume-decr': 0.25, 'cheek/r-cheek-volume-decr': 0.25,
}
HAIRS = ['short02', 'short04', 'short01', 'afro01', 'short03']   # stil 0..4 (5 = kel)

# --- kit bölgeleri (shader ile aynı eşikler)
WAIST, HEM, SOCK, BAND, SLEEVE = 0.95, 0.71, 0.455, 0.48, 1.28

def vnormals(p, T):
    n = np.zeros_like(p)
    fn = np.cross(p[T[:, 1]] - p[T[:, 0]], p[T[:, 2]] - p[T[:, 0]])
    for k in range(3): np.add.at(n, T[:, k], fn)
    l = np.linalg.norm(n, axis=1, keepdims=True); l[l == 0] = 1
    return n / l

def groups(W):
    arm = W[:, [6, 7, 8, 9, 10, 11]].sum(1)
    head = W[:, 5]
    leg = W[:, [12, 13, 14, 15, 16, 17]].sum(1)
    return arm, head, leg

def inflate(p, n, W):
    arm, head, leg = groups(W)
    y = p[:, 1]
    d = np.zeros(len(p))
    torso = (arm < 0.5) & (head < 0.5)
    back = np.clip(-p[:, 2] / 0.09, 0, 1)
    r = np.hypot(p[:, 0], p[:, 2] - 0.005)
    collar = 1.45 + 0.07 * back
    neck = (r < 0.106) & (y > collar - 0.012)
    shirt = torso & (y > WAIST) & ~neck
    d[shirt] = 0.007 + 0.006 * np.clip((1.15 - y[shirt]) / 0.2, 0, 1)
    d[shirt] *= np.clip(np.maximum((r[shirt] - 0.106) / 0.02, (collar[shirt] - 0.012 - y[shirt]) / 0.02), 0, 1)
    sl = (arm >= 0.5) & (y > SLEEVE)
    d[sl] = 0.008
    sh = (arm < 0.5) & (head < 0.5) & (y <= WAIST) & (y > HEM)
    d[sh] = 0.011
    so = (arm < 0.5) & (y < BAND) & (y > 0.1)
    d[so] = 0.002
    return p + n * d[:, None]

def expand(pos, nrm, W, T, UT, uv, cls, extra=None):
    """(köşe, uv) çiftlerine aç; Godot dizileri."""
    pairs = {}
    idx = []
    vs = []; us = []
    for t, u in zip(T.reshape(-1), UT.reshape(-1)):
        k = (int(t), int(u))
        j = pairs.get(k)
        if j is None:
            j = len(vs); pairs[k] = j; vs.append(k[0]); us.append(k[1])
        idx.append(j)
    vs = np.array(vs); us = np.array(us)
    P = pos[vs]; N = nrm[vs]; UV = uv[us].copy(); UV[:, 1] = 1 - UV[:, 1]
    Wv = W[vs]
    order = np.argsort(-Wv, axis=1)[:, :4]
    wt = np.take_along_axis(Wv, order, 1); wt /= wt.sum(1, keepdims=True)
    arm, head, leg = groups(Wv)
    col = np.stack([np.full(len(vs), cls / 16.0), arm, head, leg], 1)
    rest = np.concatenate([P, np.zeros((len(P), 1))], 1)
    return dict(P=P, N=N, UV=UV, B=order, Wt=wt, C=col, R=rest, I=np.array(idx, np.int64))

def double(T, UT):
    return np.concatenate([T, T[:, ::-1]]), np.concatenate([UT, UT[:, ::-1]])

def merge(parts):
    out = {k: [] for k in parts[0]}
    off = 0
    for p in parts:
        for k in p:
            out[k].append(p[k] + off if k == 'I' else p[k])
        off += len(p['P'])
    return {k: np.concatenate(v) for k, v in out.items()}

def write(path, m):
    n = len(m['P']); ni = len(m['I'])
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'DPM1', n, ni))
        f.write(m['P'].astype('<f4').tobytes())
        f.write(m['N'].astype('<f4').tobytes())
        f.write(m['UV'].astype('<f4').tobytes())
        f.write(m['C'].astype('<f4').tobytes())
        f.write(m['B'].astype('<i4').tobytes())
        f.write(m['Wt'].astype('<f4').tobytes())
        f.write(m['R'].astype('<f4').tobytes())
        # Godot: saat yönündeki üçgen ön yüzdür (MH saat tersine)
        f.write(m['I'].reshape(-1, 3)[:, ::-1].astype('<i4').tobytes())
    return n, ni

def part(file, pos, maps, cls, dbl=False, infl=False, extra_scale=None):
    P = c.proxy(file, pos)
    g = c.repose(c.to_m(P['pos']), P['W'], maps)
    T, UT = c.tris(P['fs'], P['fv'], P['fu'])
    if cls == 14:   # saydam kornea katmanını at (doku köşesindeki disk)
        mu = P['uv'][UT].mean(1)
        keep = ~((mu[:, 0] > 0.82) & ((mu[:, 1] < 0.18) | (mu[:, 1] > 0.82)))
        T, UT = T[keep], UT[keep]
    n = vnormals(g, T)
    if infl:
        g = inflate(g, n, P['W'])
        n = vnormals(g, T)
    if dbl:
        T2, U2 = double(T, UT)
        a = expand(g, n, P['W'], T, UT, P['uv'], cls)
        b = expand(g, -n, P['W'], T[:, ::-1], UT[:, ::-1], P['uv'], cls)
        return merge([a, b])
    return expand(g, n, P['W'], T, UT, P['uv'], cls)

def build_variant(i, v):
    eth, mus, wei, heads = v
    pos = mh.body(mus, wei, eth)
    for k, w in {**ATHLETE, **MALE_FACE, **heads}.items(): mh.apply(pos, k, w)
    maps = c.bone_maps(pos)
    for lod, (bodyf, eyef) in enumerate([('proxies/body_male_generic.pack', 'proxies/eyes_high-poly.pack'),
                                          ('proxies/body_male1591.pack', 'proxies/eyes_low-poly.pack')]):
        parts = [part(bodyf, pos, maps, 0, infl=True),
                 part(eyef, pos, maps, 14),
                 part('proxies/shoes_shoes06.pack', pos, maps, 6)]
        if lod == 0:
            parts.append(part('proxies/eyebrows_eyebrow002.pack', pos, maps, 13, dbl=True))
            parts.append(part('proxies/eyelashes_eyelashes01.pack', pos, maps, 15, dbl=True))
        m = merge(parts)
        print('body', i, lod, write(f'{OUT}/body_{i}_{lod}.bin', m))
    for h, name in enumerate(HAIRS):
        m = part(f'proxies/hair_{name}.pack', pos, maps, 7, dbl=True)
        print('hair', i, h, write(f'{OUT}/hair_{i}_{h}.bin', m))

if __name__ == '__main__':
    sel = [int(x) for x in sys.argv[2:]] or range(len(VARIANTS))
    for i in sel:
        build_variant(i, VARIANTS[i])
