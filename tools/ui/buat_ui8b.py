"""v8 (kit ke-2): potong 'Dark Magic Pixel UI Kit' (sumber_v8/dark_magic_ui2.png) -> aset *3 (nama sama dengan v7).
Roda musim tidak berputar: roda3.png (redup) + roda3_q0..q3.png (kuadran musim menyala).
Pakai (dari folder ini): python3 buat_ui8b.py"""
import json
import numpy as np
from PIL import Image
from scipy import ndimage as nd

U = '../../assets/ui/'
src = Image.open('sumber_v8/dark_magic_ui2.png').convert('RGB')
A = np.array(src).astype(float)
bg = nd.median_filter(A[::4, ::4], size=(25, 25, 1))
bg = nd.zoom(bg, (A.shape[0] / bg.shape[0], A.shape[1] / bg.shape[1], 1), order=1)
FG = np.abs(A - bg).sum(2) > 45
FG = nd.binary_fill_holes(nd.binary_closing(FG, iterations=2))
BASE = np.dstack([np.array(src), np.zeros(A.shape[:2], np.uint8)])


def cut(arr, x0, y0, x1, y1, solid=False):
    m = FG[y0:y1, x0:x1].copy()
    lb, n = nd.label(m)
    if n:
        sz = np.bincount(lb.ravel()); sz[0] = 0
        keep = sz > max(400, sz.max() * 0.02); keep[0] = False; m = keep[lb]
    m = nd.binary_fill_holes(m)
    if solid: m = nd.binary_fill_holes(nd.binary_closing(m, iterations=4))
    m = nd.binary_erosion(m, iterations=1)
    out = arr[y0:y1, x0:x1].copy(); out[..., 3] = m * 255
    im = Image.fromarray(out); bb = im.getbbox()
    return im.crop(bb), (x0 + bb[0], y0 + bb[1])


def save(im, name, w=None):
    if w: im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(U + name + '.png'); print(name, im.size)
    return im


def flat(arr, x0, y0, x1, y1, ref):
    """isi kotak dengan warna perkamen rata dari titik ref (hapus teks contoh)"""
    c = np.median(arr[ref[1] - 2:ref[1] + 3, ref[0] - 2:ref[0] + 3, :3].reshape(-1, 3), 0)
    nz = (np.random.default_rng(x0).random((y1 - y0, x1 - x0, 1)) - 0.5) * 5
    arr[y0:y1, x0:x1, :3] = np.clip(c + nz, 0, 255).astype(np.uint8)


for (x0, y0, x1, y1), n in [((41, 6, 216, 162), 'ikon_tas3'), ((229, 6, 384, 156), 'ikon_setting3'), ((403, 10, 548, 150), 'ikon_peta3'),
                            ((564, 14, 686, 143), 'ikon_shortcut3'), ((704, 8, 894, 161), 'ikon_buku3'), ((906, 4, 1060, 157), 'ikon_toko3'),
                            ((1071, 4, 1221, 150), 'ikon_build3'), ((1234, 4, 1367, 153), 'ikon_sampah3'), ((1396, 36, 1502, 141), 'ikon_tutup3'),
                            ((140, 177, 205, 266), 'ikon_kiri3'), ((249, 177, 319, 266), 'ikon_kanan3')]:
    im, _ = cut(BASE, x0, y0, x1, y1)
    if n in ('ikon_kiri3', 'ikon_kanan3'):     # panah polos -> beri lingkaran gelap agar mudah ditekan
        s = 128; c = Image.new('RGBA', (s, s), (0, 0, 0, 0)); yy, xx = np.mgrid[0:s, 0:s]
        d = np.hypot(xx - s / 2 + .5, yy - s / 2 + .5); a = np.zeros((s, s, 4), np.uint8)
        a[d < 60] = (67, 40, 70, 255); a[d < 54] = (52, 30, 56, 255)
        c = Image.fromarray(a); im.thumbnail((70, 84), Image.LANCZOS)
        c.alpha_composite(im, ((s - im.width) // 2 + (4 if n == 'ikon_kanan3' else -4), (s - im.height) // 2)); im = c
    save(im, n, 128)

# ---- status ----
st = BASE.copy()
flat(st, 597, 511, 778, 546, (590, 528))          # "/ /" contoh tanggal
flat(st, 870, 511, 988, 546, (864, 528))          # "00 : 00" contoh jam
flat(st, 390, 510, 494, 546, (392, 528))
status, (X0, Y0) = cut(st, 64, 424, 1452, 616, solid=True)
W, H = status.size
def rel(x0, y0, x1, y1): return [round((x0 - X0) / W, 4), round((y0 - Y0) / H, 4), round((x1 - X0) / W, 4), round((y1 - Y0) / H, 4)]
cx, cy, r = 207, 520, 84
yy, xx = np.mgrid[-r:r, -r:r]; circ = (xx + .5) ** 2 + (yy + .5) ** 2 <= (r - 1) ** 2
wheel = BASE[cy - r:cy + r, cx - r:cx + r].copy(); wheel[..., 3] = circ * 255
inner = (xx + .5) ** 2 + (yy + .5) ** 2 <= 74 ** 2
gem = (xx + .5) ** 2 + (yy + .5) ** 2 <= 15 ** 2
dim = wheel.copy(); dim[inner & ~gem, :3] = (dim[inner & ~gem, :3] * 0.45).astype(np.uint8)
Image.fromarray(dim).save(U + 'roda3.png')
quads = [(yy < 0) & (xx < 0), (yy < 0) & (xx >= 0), (yy >= 0) & (xx < 0), (yy >= 0) & (xx >= 0)]   # semi, panas, gugur, dingin
for i, q in enumerate(quads):
    sel = inner & ~gem & q
    o = np.zeros_like(wheel); o[sel] = wheel[sel]
    o[sel, :3] = np.clip(o[sel, :3].astype(float) * 1.18 + 12, 0, 255).astype(np.uint8)
    Image.fromarray(o).save(U + f'roda3_q{i}.png')
print('roda3 + 4 kuadran')
# roda dihapus dari gambar status (digambar terpisah di atasnya)
save(status, 'status3')
L = {'roda': rel(cx - r, cy - r, cx + r, cy + r), 'lv': rel(390, 510, 494, 546), 'tanggal': rel(597, 511, 778, 546),
     'jam': rel(870, 511, 988, 546), 'bunga': [0.0, 0.0, 0.001, 0.001],
     'koin': [rel(1086 + i * 33.0, 489, 1086 + (i + 1) * 33.0, 523) for i in range(8)],
     'kristal': [rel(1086 + i * 32.8, 536, 1086 + (i + 1) * 32.8, 570) for i in range(6)]}

# ---- shortcut bar ----
bar, _ = cut(BASE, 80, 262, 1450, 418, solid=True)
b = np.array(bar).astype(int)
cream = (b[..., 3] > 0) & (b[..., 0] > 200) & (b[..., 1] > 160) & (b[..., 2] > 110)
lab, n = nd.label(cream); boxes = []
for sl in nd.find_objects(lab):
    h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
    if h > b.shape[0] * 0.30 and 30 < w < 120: boxes.append((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))
boxes.sort(); Hb, Wb = b.shape[:2]
print('slot', len(boxes))
slot = [[round((x0 - 3) / Wb, 4), round((y0 - 3) / Hb, 4), round((x1 + 3) / Wb, 4), round((y1 + 3) / Hb, 4)] for x0, y0, x1, y1 in boxes]
save(bar, 'bar_shortcut3')
x0, y0, x1, y1 = boxes[0]
kt = np.array(bar.crop((x0 - 4, y0 - 4, x1 + 4, y1 + 4))); hh = kt.shape[0] // 2
kt[hh:] = kt[:kt.shape[0] - hh][::-1]                      # bawah = cermin atas (tanpa tab angka)
save(Image.fromarray(kt), 'kotak3', 52)
lay = json.load(open(U + 'tata_letak.json'))
lay['status3'] = L
lay['shortcut3'] = {'slot': slot, 'sampah': [round((boxes[-1][2] + 6) / Wb, 4), 0.16, 0.95, 0.86]}
json.dump(lay, open(U + 'tata_letak.json', 'w'), indent=1)

# ---- tombol ----
light, _ = cut(BASE, 384, 168, 742, 276, solid=True)
save(light, 'tombol_panjang3', 289); save(light, 'tombol_pendek3', 289); save(light, 'tombol_kecil3', 170)
def onparch(x0, y0, x1, y1):
    sub = BASE[y0:y1, x0:x1].copy(); c = sub[..., :3].astype(int)
    parch = (c[..., 0] > 175) & (c[..., 1] > 135) & (c[..., 2] > 95)
    mk = nd.binary_fill_holes(~parch); lb_, n_ = nd.label(mk); szz = np.bincount(lb_.ravel()); szz[0] = 0
    sub[..., 3] = nd.binary_erosion(lb_ == szz.argmax()) * 255
    im = Image.fromarray(sub); return im.crop(im.getbbox())
save(onparch(156, 918, 321, 984), 'tombol_ya3', 157)
save(onparch(328, 918, 493, 984), 'tombol_tidak3', 157)

# ---- panel ----
big, _ = cut(BASE, 576, 604, 1510, 1018, solid=True); save(big, 'panel_besar3')
sm = BASE.copy(); sm[915:990, 150:500, :3] = sm[840:915, 150:500, :3]
small, _ = cut(sm, 90, 770, 554, 1016, solid=True); save(small, 'panel_kecil3')
