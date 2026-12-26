"""3.38: forma, kol ve şort için yerine göre çizilmiş kıvrım dokusu (kumas.png, 1024x1024). R,G: yükseklik eğimi (yatay, aşağı), B: kıvrım gölgesi.
Kıvrımlar gerçek formadaki gibi koltuk altından göğse, belde yatay-çapraz, şortta kasıktan dışa akar: gürültü, bir yön alanı boyunca sürüklenir (LIC).
Satırlar: 0-.60 gövde (y 1.52-.85), .62-.80 kol (y 1.46-1.22), .82-1 şort (y .90-.59). U gövdede kuv.x, kolda ve şortta uzuv çevresi (sol ayna).
python3 tools/players/kumas.py native/assets/players/tex"""
import sys, numpy as np
from PIL import Image
OUT = sys.argv[1]; N = 1024; rng = np.random.default_rng(11)
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(a, sx, sy):
    p = int(4 * sy) + 2; q = np.pad(a, ((p, p), (0, 0)), 'reflect'); fy = np.fft.fftfreq(q.shape[0])[:, None]; fx = np.fft.rfftfreq(q.shape[1])
    return np.fft.irfft2(np.fft.rfft2(q) * np.exp(-2 * np.pi ** 2 * ((fx * sx) ** 2 + (fy * sy) ** 2)), q.shape)[p:-p]
def al(h, x, y):
    H, W = h.shape; y = np.clip(y, 0, H - 1.001); i = y.astype(int); fy = y - i; xx = np.floor(x); fx = x - xx; j = xx.astype(int) % W; k = (j + 1) % W
    return (h[i, j] * (1 - fx) + h[i, k] * fx) * (1 - fy) + (h[i + 1, j] * (1 - fx) + h[i + 1, k] * fx) * fy
def lic(sig, dx, dy, L, px, py):
    """sig: enine dalga (m); L: boyuna uzunluk (m); px,py: piksel boyu (m)"""
    H, W = dx.shape; n = blur(rng.standard_normal((H, W)), sig / px, sig / py); n /= n.std(); s = 0; w = 0; K = 22; X0, Y0 = np.meshgrid(np.arange(W, dtype=float), np.arange(H, dtype=float))
    for yon in (1, -1):
        X, Y = X0.copy(), Y0.copy()
        for k in range(K):
            a = np.cos(k / K * np.pi / 2) ** 2; s = s + al(n, X, Y) * a; w += a; X += yon * al(dx, X, Y) * L / K / px; Y += yon * al(dy, X, Y) * L / K / py
    s = s / w; s -= s.mean(); return s / s.std()
def yap(H, C, boy, yon, guc, kat):
    """H satır, C çevre (m), boy (m); yon(s, d) -> yön (s çevre boyunca m, d aşağı m); guc(s, d) genlik çarpanı"""
    px, py = C / N, boy / H; S, D = np.meshgrid((np.arange(N) + .5) * px, (np.arange(H) + .5) * py); dx, dy = yon(S, D); q = np.hypot(dx, dy) + 1e-9; dx /= q; dy /= q; h = 0
    for sig, L, amp, kes in kat:
        k = lic(sig, dx, dy, L, px, py); k = blur(k, .0022 / px, .0022 / py); r = np.where(k > 0, k, k * .55) - kes * np.exp(-((k + .9) / .5) ** 2); h = h + amp * r
    h = blur(h * guc(S, D), .0022 / px, .0022 / py); gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2 / px; gy = np.gradient(h, py, axis=0); cav = h - blur(h, .016 / px, .016 / py); return gx, gy, cav, h
def cev(a, C): return (a + C / 2) % C - C / 2                       # çevrede en kısa fark
gur = lambda H, s, k: (lambda z: z / z.std())(blur(np.random.default_rng(k).standard_normal((H, N)), s, s))
# --- gövde
C, B, H = .95, .67, 614; n1, n2 = gur(H, 70, 1), gur(H, 60, 2)
def yg(S, D):
    y = 1.52 - D; X = 0; Y = 0
    for a in (0., .5):
        ds = cev(S - a * C, C); dv = D - (1.52 - 1.37); r = np.hypot(ds, dv) + .01; w = np.exp(-r / .15) * 2.2; X = X + w * ds / r; Y = Y + w * (dv / r + .25)
    asa = .55; X = X + asa * (.35 * n1); Y = Y + asa * (.8 + .2 * n2)
    be = ss(1.10, 1.00, y) * ss(.86, .90, y) * 1.1; X = X + be * (1.0 + .3 * n1); Y = Y + be * (.45 * n2 - .35 * np.cos((S / C - .25) * 4 * np.pi)); return X, Y
def gg(S, D):
    y = 1.52 - D; yan = np.exp(-(cev(S, C) / .10) ** 2) + np.exp(-(cev(S - C / 2, C) / .10) ** 2); kol = 0
    for a in (0., .5): kol = kol + np.exp(-(np.hypot(cev(S - a * C, C), D - .16) / .13) ** 2)
    return np.clip(.20 + .5 * kol + .35 * yan * ss(1.32, 1.2, y) + .75 * ss(1.20, 1.0, y), 0, 1.1) * ss(1.50, 1.42, y) * (.75 + .25 * np.clip(n1, -1, 1)) * (1 - .4 * ss(.90, .86, y))
G = yap(H, C, B, yg, gg, ((.013, .16, .0042, .55), (.0060, .09, .0011, .5)))
# --- kol
C2, B2, H2 = .40, .24, 184; m1 = gur(H2, 50, 3)
def yk(S, D): ds = cev(S - .5 * C2, C2); return ds * 4 + .6 * m1 + .5, 1.0 + .25 * m1
K = yap(H2, C2, B2, yk, lambda S, D: (.45 + .55 * np.exp(-(cev(S - .5 * C2, C2) / .09) ** 2)) * ss(0, .06, D) * (1 - .5 * ss(.20, .235, D)), ((.010, .10, .0030, .5), (.005, .06, .0008, .5)))
# --- şort: U .5 iç bacak (kasık), .25 ön
C3, B3, H3 = .62, .31, 184; q1 = gur(H3, 55, 4)
def ys(S, D): ds = cev(S - .5 * C3, C3); w = np.exp(-np.hypot(ds, D - .06) / .12) * 1.6; r = np.hypot(ds, D - .06) + .01; return w * ds / r + .35 * q1, w * (D - .06) / r + .9
O = yap(H3, C3, B3, ys, lambda S, D: (.55 + .45 * np.exp(-(cev(S - .5 * C3, C3) / .14) ** 2)) * ss(.0, .05, D) * (1 - .4 * ss(.27, .30, D)), ((.013, .13, .0040, .5), (.006, .08, .0010, .5)))
im = np.zeros((N, N, 3)); im[..., :2] = .5; im[..., 2] = .75
for (gx, gy, cav, h), v0, Hh in ((G, 0, H), (K, 635, H2), (O, 840, H3)):
    print('eğim', round(np.hypot(gx, gy).std(), 3), round(np.abs(gx).max(), 2), 'boy mm', round(h.max() * 1000, 1), round(h.min() * 1000, 1)); im[v0:v0 + Hh] = np.stack([.5 + gx * .6, .5 + gy * .6, .75 + cav * 90], -1)
Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{OUT}/kumas.png'); g = np.clip(.62 - im[..., 0] * .5 + .25 - (im[..., 1] - .5) * .5 , 0, 1) * (.5 + .5 * np.clip(im[..., 2], 0, 1)); Image.fromarray((np.clip(g, 0, 1) * 255).astype(np.uint8)).save('/tmp/kumas_on.png')
