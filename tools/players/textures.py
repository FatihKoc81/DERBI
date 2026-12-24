"""3.31: kumaş kıvrım dokusu ve forma isim/numara harf levhası üretir (numpy + Pillow).
python3 tools/players/textures.py native/assets/players/tex [DejaVuSans-Bold.ttf]"""
import sys, json, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
OUT = sys.argv[1]; FONT = sys.argv[2] if len(sys.argv) > 2 else '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
rng = np.random.default_rng(7)

def field(n, sx, sy, rot=0.0, p=1.0):
    """Döşenebilir yönlü gürültü (FFT): sx, sy = doku genişliğine göre dalga ölçeği."""
    f = np.fft.fftfreq(n) * n; X, Y = np.meshgrid(f, f); c, s = np.cos(rot), np.sin(rot); U, V = X * c + Y * s, -X * s + Y * c
    a = np.exp(-((U * sx) ** 2 + (V * sy) ** 2)); a[0, 0] = 0
    z = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * a).real; return z / z.std()

def warp(h, dx, dy):
    n = len(h); y, x = np.mgrid[0:n, 0:n]; x = (x + dx) % n; y = (y + dy) % n; i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j
    g = lambda a, b: h[a % n, b % n]
    return (g(i, j) * (1 - fx) + g(i, j + 1) * fx) * (1 - fy) + (g(i + 1, j) * (1 - fx) + g(i + 1, j + 1) * fx) * fy

def cloth(n=512):
    # uzun, çoğu dikey-çapraz kıvrımlar + kısa çekme kırışıkları; sırtları yumuşak, çukurları keskin
    h = np.zeros((n, n))
    for sx, sy, r, w in ((0.62, 0.12, 0.16, 1.0), (0.42, 0.13, -0.42, 0.8), (0.30, 0.09, 0.75, 0.45), (0.26, 0.07, -0.12, 0.35)):
        k = warp(field(n, sx, sy, r), field(n, .3, .3) * 14, field(n, .3, .3) * 14); h += w * (1.0 - np.sqrt(np.abs(k) + 0.03) * 1.1)
    h = (h - h.mean()) / h.std(); F = np.fft.fft2(h); f = np.fft.fftfreq(n); X, Y = np.meshgrid(f, f); h = np.fft.ifft2(F * np.exp(-(X ** 2 + Y ** 2) * 1500)).real; h /= h.std()
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * n / 2; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * n / 2
    k = 2.8 * np.sqrt((gx ** 2 + gy ** 2).mean() / 2); lim = lambda g: np.clip(g / k * 0.5 + 0.5, 0, 1)
    cav = np.clip(0.5 + (h + 0.4) * 0.45, 0, 1)
    grain = field(n, .012, .012) * .6 + field(n, .004, .004) * .5; grain = np.clip(0.5 + grain * 0.18, 0, 1)
    Image.fromarray((np.stack([lim(gx), lim(gy), cav, grain], -1) * 255).astype(np.uint8), 'RGBA').save(f'{OUT}/cloth.png')

CH = "ABCÇDEFGĞHIİJKLMNOÖPQRSŞTUÜVWXYZ.-'"
def glyphs():
    """RG8 levha: R dolgu, G dolgu + kontur. Rakam yüksekliği 122 px, harf 28 px; yatayda daraltılmış (forma yazısı)."""
    SS = 4; W, H = 1024, 256; R = Image.new('L', (W, H)); G = Image.new('L', (W, H)); meta = {}; x = y = 2; row = 0
    def put(ch, cap, sq, ol, key, mt, mb):
        nonlocal x, y, row
        f = ImageFont.truetype(FONT, 400); a = f.getbbox('H'); s = cap * SS / (a[3] - a[1])
        b = f.getbbox(ch); pad = int(ol * SS / s) + 60; im = Image.new('L', (b[2] - b[0] + 2 * pad, 760)); ImageDraw.Draw(im).text((pad - b[0], 150), ch, 255, f)
        w = max(1, round(im.width * s * sq)); h = round(im.height * s); im = im.resize((w, h), Image.LANCZOS)
        o = im
        for _ in range(int(ol * SS / 2)): o = o.filter(ImageFilter.MaxFilter(5))
        o = o.filter(ImageFilter.GaussianBlur(SS * .6)); top = (150 + a[1]) * s; y0 = int(top - cap * mt * SS); hh = int(cap * (1 + mt + mb)) * SS
        bx = o.getbbox(); x0, x1 = bx[0], bx[2]; wd = -(-(x1 - x0) // SS); box = (x0, y0, x0 + wd * SS, y0 + hh)
        a1 = im.crop(box).resize((wd, hh // SS), Image.BOX); a2 = o.crop(box).resize((wd, hh // SS), Image.BOX)
        if x + wd + 2 > W: x = 2; y += row + 2; row = 0
        R.paste(a1, (x, y)); G.paste(a2, (x, y)); meta[key] = [x, y, wd, hh // SS]; x += wd + 2; row = max(row, hh // SS)
    for d in '0123456789': put(d, 122, .74, 5, 'n' + d, .07, .07)
    for c in CH: put(c, 28, .84, 0, c, .36, .3)
    Image.merge('RGB', (R, G, Image.new('L', (W, H)))).save(f'{OUT}/glyphs.png'); json.dump(meta, open(f'{OUT}/glyphs.json', 'w'), ensure_ascii=False); print(x, y, row)
def strand(n=256):
    """Kısa saç kabuğu için: R tel kökleri (eşik katman yüksekliğiyle), G tel tonu, B öbek (tutam) boyu."""
    a = field(n, .009, .02, 0.0); r = np.argsort(np.argsort(a.reshape(-1))).reshape(n, n) / (n * n)
    g = np.clip(.5 + .22 * field(n, .012, .07), 0, 1); b = np.clip(.5 + .25 * field(n, .09, .13), 0, 1)
    Image.fromarray((np.stack([r, g, b], -1) * 255).astype(np.uint8), 'RGB').save(f'{OUT}/strand.png')
cloth(); strand(); glyphs()
