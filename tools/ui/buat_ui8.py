"""v8: potong lembar UI 'Dark Magic RPG' (sumber_v8/dark_magic_ui.png, 1536x1024, latar gelap)
menjadi aset *3 yang dipakai game (nama file sama dengan v7 agar kode tetap jalan).
Latar dibuang: perkiraan latar (median besar) -> piksel yang beda jauh = elemen -> tutup lubang.
Pakai (dari folder ini): python3 buat_ui8.py"""
import json
import numpy as np
from PIL import Image
from scipy import ndimage as nd

U = '../../assets/ui/'
src = Image.open('sumber_v8/dark_magic_ui.png').convert('RGB')
A = np.array(src).astype(float)
bg = nd.median_filter(A[::4, ::4], size=(25, 25, 1))
bg = nd.zoom(bg, (A.shape[0] / bg.shape[0], A.shape[1] / bg.shape[1], 1), order=1)
FG = np.abs(A - bg).sum(2) > 45
FG = nd.binary_fill_holes(nd.binary_closing(FG, iterations=2))
RGBA = np.dstack([np.array(src), np.zeros(A.shape[:2], np.uint8)])


def cut(x0, y0, x1, y1, solid=False):
    """potong kotak; alpha = komponen elemen terbesar di dalamnya (tepi 1 px dikikis agar tanpa lingkaran latar)"""
    m = FG[y0:y1, x0:x1].copy()
    lb, n = nd.label(m)
    if n:
        sz = np.bincount(lb.ravel()); sz[0] = 0
        keep = sz > max(400, sz.max() * 0.02); keep[0] = False
        m = keep[lb]
    m = nd.binary_fill_holes(m)
    if solid: m = nd.binary_fill_holes(nd.binary_closing(m, iterations=4))
    m = nd.binary_erosion(m, iterations=1)
    out = RGBA[y0:y1, x0:x1].copy(); out[..., 3] = m * 255
    im = Image.fromarray(out)
    return im.crop(im.getbbox()), (x0, y0)


def save(im, name, w=None):
    if w: im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(U + name + '.png'); print(name, im.size)
    return im


def parchment_fill(arr, x0, y0, x1, y1, ref_dy):
    """hapus teks contoh: salin tekstur perkamen dari baris di atas/bawahnya"""
    arr[y0:y1, x0:x1, :3] = arr[y0 + ref_dy:y1 + ref_dy, x0:x1, :3]


# ---- ikon atas & tombol bulat ----
for (x0, y0, x1, y1), n in [((60, 5, 242, 162), 'ikon_tas3'), ((258, 5, 416, 156), 'ikon_setting3'), ((431, 7, 596, 156), 'ikon_peta3'),
                            ((613, 7, 768, 153), 'ikon_shortcut3'), ((788, 13, 964, 158), 'ikon_buku3'), ((980, 5, 1139, 151), 'ikon_toko3'),
                            ((1157, 7, 1321, 152), 'ikon_build3'), ((1339, 0, 1479, 156), 'ikon_sampah3'),
                            ((47, 200, 179, 334), 'ikon_tutup3'), ((188, 197, 316, 331), 'ikon_kiri3'), ((324, 196, 451, 331), 'ikon_kanan3')]:
    save(cut(x0, y0, x1, y1)[0], n, 128)

# ---- status: roda musim terpisah (berputar), teks contoh dihapus ----
st = RGBA.copy()
parchment_fill(st, 1003, 203, 1183, 252, 0)       # placeholder diisi di bawah
for (x0, y0, x1, y1) in [(1004, 204, 1182, 251), (1275, 206, 1400, 249)]:
    # isi mulus: tiap baris = peralihan warna dari tepi kiri ke kanan + sedikit butir perkamen
    left = st[y0:y1, x0 - 3:x0 - 1, :3].astype(float).mean(1); right = st[y0:y1, x1 + 1:x1 + 3, :3].astype(float).mean(1)
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    fill = right[:, None] * np.ones_like(t)   # tepi kiri = ikon, jadi pakai warna perkamen tepi kanan
    fill = nd.gaussian_filter(fill, (2, 0, 0)) + (np.random.default_rng(x0).random((y1 - y0, x1 - x0, 1)) - 0.5) * 6
    st[y0:y1, x0:x1, :3] = np.clip(fill, 0, 255).astype(np.uint8)
RGBA_save = RGBA; RGBA = st
status, (sx, sy) = cut(484, 150, 1486, 382, solid=True)
RGBA = RGBA_save
bb = Image.fromarray(st[150:382, 484:1486]).getbbox()
ox, oy = 484, 150
mfull = FG[150:382, 484:1486]
ys, xs = np.where(mfull); X0, Y0 = xs.min() + ox, ys.min() + oy
W, H = status.size
def rel(x0, y0, x1, y1): return [round((x0 - X0) / W, 4), round((y0 - Y0) / H, 4), round((x1 - X0) / W, 4), round((y1 - Y0) / H, 4)]
cx, cy, r = 613, 270, 84
roda = RGBA[cy - r:cy + r, cx - r:cx + r].copy()
yy, xx = np.mgrid[-r:r, -r:r]
roda[..., 3] = ((xx + .5) ** 2 + (yy + .5) ** 2 <= (r - 1) ** 2) * 255
Image.fromarray(roda).save(U + 'roda3.png'); print('roda3', roda.shape)
save(status, 'status3')
L = {'roda': rel(cx - r, cy - r, cx + r, cy + r), 'lv': rel(816, 217, 908, 245), 'tanggal': rel(1006, 208, 1180, 248),
     'jam': rel(1277, 208, 1426, 248), 'bunga': [0.0, 0.0, 0.0026, 0.0204],
     'koin': [rel(841 + i * 28.1, 282, 841 + (i + 1) * 28.1, 314) for i in range(8)],
     'kristal': [rel(1191 + i * 32.5, 282, 1191 + (i + 1) * 32.5, 314) for i in range(6)]}

# ---- shortcut bar: kotak slot dideteksi otomatis ----
bar, _ = cut(62, 368, 1475, 524, solid=True)
b = np.array(bar).astype(int)
cream = (b[..., 3] > 0) & (b[..., 0] > 200) & (b[..., 1] > 160) & (b[..., 2] > 110)
lab, n = nd.label(cream)
boxes = []
for sl in nd.find_objects(lab):
    h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
    if h > b.shape[0] * 0.35 and 30 < w < 120:
        boxes.append((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))
boxes.sort()
Hb, Wb = b.shape[:2]
print('slot', len(boxes))
slot = [[round((x0 - 3) / Wb, 4), round((y0 - 3) / Hb, 4), round((x1 + 3) / Wb, 4), round((y1 + 3) / Hb, 4)] for x0, y0, x1, y1 in boxes]
save(bar, 'bar_shortcut3')
x0, y0, x1, y1 = boxes[0]
kot = bar.crop((x0 - 5, y0 - 5, x1 + 5, y1 + 5))
save(kot, 'kotak3', 52)
trash_x0 = boxes[-1][2] + 6
lay = json.load(open(U + 'tata_letak.json'))
lay['status3'] = L
lay['shortcut3'] = {'slot': slot, 'sampah': [round(trash_x0 / Wb, 4), 0.14, 0.985, 0.88]}
json.dump(lay, open(U + 'tata_letak.json', 'w'), indent=1)

# ---- tombol ----
light, _ = cut(62, 540, 420, 638, solid=True)
save(light, 'tombol_panjang3', 289); save(light, 'tombol_pendek3', 289)
save(light, 'tombol_kecil3', 170)
# tombol ungu kecil (dari panel kecil) = Yes / No
sub = RGBA[914:988, 100:258].copy(); c = sub[..., :3].astype(int)
parch = (c[..., 0] > 185) & (c[..., 1] > 145) & (c[..., 2] > 100)
mk = nd.binary_fill_holes(~parch); lb_, n_ = nd.label(mk); szz = np.bincount(lb_.ravel()); szz[0] = 0; mk = lb_ == szz.argmax()
sub[..., 3] = nd.binary_erosion(mk) * 255
ya = Image.fromarray(sub); ya = ya.crop(ya.getbbox())
save(ya, 'tombol_ya3', 157); save(ya, 'tombol_tidak3', 157)

# ---- panel ----
big, _ = cut(465, 522, 1486, 1013, solid=True)
save(big, 'panel_besar3')
sm = RGBA.copy()
sm[912:990, 100:420, :3] = sm[832:910, 100:420, :3]   # hapus 2 tombol di panel kecil (salin perkamen di atasnya)
RGBA_save = RGBA; RGBA = sm
small, _ = cut(47, 733, 475, 1016, solid=True)
RGBA = RGBA_save
save(small, 'panel_kecil3')
