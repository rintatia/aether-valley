"""v8 (tema gelap): panggang lanskap dari 3 lembar medan di sumber_v8/ (160x128 px, petak 32 px):
  tanah.png, rumput_terang.png, rumput_gelap.png
  susunan lembar: blok besar 3x3 (x32-127, y0-95), strip tegak (x0-31), strip datar (y96-127), petak tunggal (x128-159).
Rumput = dataran sedikit terangkat: tepi atas/samping berupa helai, tepi bawah memperlihatkan muka tanah.
Logika v7 dipertahankan (noise berlapis + dither, gelap dekat sabuk hutan, helai, taburan bunga berkelompok)
dan diperhalus: bentuk organik per piksel (bukan tangga petak), isi diambil dari potongan acak blok besar
(tidak berulang), sambungan dua rumput dibaur dither, lalu diberi warna gelap.
Hasil 2x lebih tajam: potongan 2048 px gambar = 1024 px dunia, info.json "skala": 2, .import (VRAM + mipmap).
Pakai: python3 bake_v8.py <ladang|hutan|danau>"""
from PIL import Image
import numpy as np, sys, os, json
from scipy.ndimage import gaussian_filter, zoom as nzoom, distance_transform_edt, label, binary_dilation, \
    binary_erosion, map_coordinates

MID = sys.argv[1] if len(sys.argv) > 1 else 'ladang'
MAP = json.load(open(f'../../data/maps/{MID}.json'))
if 'rows_v7' not in MAP: MAP['rows_v7'] = MAP['rows']          # tata letak asli disimpan (aman dipanggang ulang)
G0 = np.array([list(r) for r in MAP['rows_v7']])

# ---------------- Farm berbukit: tebing di atas + terasering (ladang saja) ----------------
TERAS = MID == 'ladang'
LEDGES = []          # (fungsi garis atas muka teras dalam piksel gambar, tinggi muka px, tangga [(cx0, cx1)], lembar)
CLIFF = None
if TERAS:
    from collections import deque
    R0, C0 = G0.shape; PX = 32                               # 1 petak peta = 32 px dunia
    xs_px = np.arange(C0 * PX, dtype=np.float32)
    def wave(base, amp, seed):
        r = np.random.default_rng(seed)
        n = gaussian_filter(r.standard_normal(C0 * PX // 8), 20, mode='wrap'); n = np.repeat(n / (n.std() + 1e-6), 8)
        return (base * PX + amp * PX * np.sin(xs_px / (C0 * PX) * np.pi * r.uniform(1.6, 2.4) + r.uniform(0, 6.28))
                + 0.55 * PX * n).astype(np.int32)
    belt0 = G0 == '#'
    top_belt = max(int(np.argmax(~belt0[:, x])) for x in range(20, C0 - 20))
    # bagian atas peta = BUKIT: dataran tinggi berumput yang bisa didaki lewat 2 lereng tanah.
    # tepi bukit melengkung alami (lebih menjorok ke bawah di tengah, naik ke samping) dengan muka tebing batu.
    # bagian atas peta = kaki BUKIT: tebing tinggi menyusuri tepi atas (bukan di tengah), puncak bukit berpohon di atasnya
    # seperti tebing Stardew: garis tebing tidak lurus - menjorok & mundur per ruas, sudut membulat; satu celah jalan naik
    r_ = np.random.default_rng(72); off = np.zeros(C0 * PX, np.float32); x_ = 0
    while x_ < C0 * PX:
        ln_ = int(r_.integers(6, 15)) * PX; off[x_:x_ + ln_] = r_.choice([-1.5, -0.5, 0, 0.5, 1, 2]) * PX; x_ += ln_
    off = gaussian_filter(off, PX * 0.35)
    cl = ((top_belt + 8.5) * PX + off + wave(0, 0.3, 73)).astype(np.int32)
    CUT = (59, 62)
    LEDGES.append((cl, 104, [CUT], 'tebing'))
    g = G0.copy()
    for yl, fh, ramps, _ in LEDGES:
        for cx in range(C0):
            if any(a <= cx <= b for a, b in ramps): continue
            ya = yl[cx * PX + PX // 2]
            for r in range(int((ya + 10) // PX), int((ya + fh - 10) // PX) + 1):
                if 0 <= r < R0 and g[r, cx] == '.': g[r, cx] = '#'
    for yl, fh, ramps, _ in LEDGES:
        for cx in range(C0):
            if any(a <= cx <= b for a, b in ramps): continue
            ya = yl[cx * PX + PX // 2]
            for r in range(int((ya + 10) // PX), int((ya + fh - 10) // PX) + 1):
                if 0 <= r < R0 and g[r, cx] == '.': g[r, cx] = '#'
    # cek: semua teras terjangkau dari titik muncul & semua gerbang
    sp0 = tuple(np.argwhere(g == 'P')[0]); seen = np.zeros(g.shape, bool); q = deque([sp0]); seen[sp0] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny_, nx_ = y + dy, x + dx
            if 0 <= ny_ < R0 and 0 <= nx_ < C0 and not seen[ny_, nx_] and g[ny_, nx_] != '#':
                seen[ny_, nx_] = True; q.append((ny_, nx_))
    open_ = g != '#'
    for gy, gx in np.argwhere(np.isin(g, list('<>^v'))): assert seen[gy, gx], 'gerbang tak terjangkau'
    g[open_ & ~seen] = '#'                      # kantong kecil terkurung tebing ditutup
    MAP['rows'] = [''.join(r) for r in g]
    MAP['_note'] = MAP['_note'].split(' | v8')[0] + " | v8: Farm dengan kaki bukit di tepi atas (tebing tinggi, puncak berpohon; '#' = tebing)"
    json.dump(MAP, open(f'../../data/maps/{MID}.json', 'w'), ensure_ascii=False, indent=1)
    G0 = g
F = 2                                            # grid logis halus: 2x2 sel per petak peta
G = np.repeat(np.repeat(G0, F, 0), F, 1)
ROWS, COLS = G.shape
SEED = {'ladang': 11, 'hutan': 23, 'danau': 31}.get(MID, 5)
T = 16; W, H = COLS * T, ROWS * T                # dipanggang pada skala dunia (1 piksel seni = 1 piksel dunia)
SK = 2; CHW = 1024; CH = CHW * SK                # lalu diperbesar 2x saat disimpan (tajam saat di-zoom)
WW, HH = W, H
rng = np.random.default_rng(SEED)
LUMW = np.array([30, 59, 11])

# ---------------- lembar medan ----------------
ZONES = ['rumput_gelap', 'rumput_terang', 'hijau_tua', 'hijau_cerah', 'gelap_pekat', 'hijau_bunga', 'kering']
ZONES += ['rumput_tanah']
KINDS = ['tanah_tua', 'tanah', 'batu_bata'] + ZONES + ['tebing', 'teras_batu', 'batu_kolom']
SHEET = {k: np.array(Image.open(f'sumber_v8/{k}.png').convert('RGBA')) for k in KINDS}
REGION = {k: (14, 62, 42, 118) for k in ZONES}                                   # y0,y1,x0,x1 isi
REGION.update({'tanah': (12, 78, 40, 120), 'tanah_tua': (12, 78, 40, 120), 'batu_bata': (16, 80, 44, 116),
               'tebing': (40, 90, 44, 116), 'teras_batu': (62, 86, 44, 116), 'batu_kolom': (10, 90, 44, 116)})


def is_flower(rgb):
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    return ((r > 150) & (r > g + 20)) | ((b > 120) & (b > g)) | ((r > 180) & (g > 160) & (b < 120))


def flower_stamps(kind):
    sub = SHEET[kind][4:92, 36:124]; m = is_flower(sub[..., :3]) & (sub[..., 3] > 0)
    lb, k = label(binary_dilation(m), structure=np.ones((3, 3)))
    out = []
    for i in range(1, k + 1):
        ys, xs = np.where((lb == i) & m)
        if len(ys) == 0: continue
        s = np.zeros((ys.max() - ys.min() + 1, xs.max() - xs.min() + 1, 4), np.uint8)
        s[ys - ys.min(), xs - xs.min()] = sub[ys, xs]
        if s.shape[0] * s.shape[1] <= 30: out.append(s)
    return out


def clean_region(kind):
    """isi blok besar tanpa bunga (bunga ditabur ulang berkelompok nanti)"""
    y0, y1, x0, x1 = REGION[kind]
    t = SHEET[kind][y0:y1, x0:x1, :3].copy()
    if kind.startswith('rumput'):
        m = is_flower(t)
        for _ in range(5):
            if not m.any(): break
            acc = np.zeros(t.shape, float); cnt = np.zeros(t.shape[:2])
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ok = ~np.roll(np.roll(m, dy, 0), dx, 1)
                    acc += np.roll(np.roll(t, dy, 0), dx, 1) * ok[..., None]; cnt += ok
            fill = m & (cnt > 0)
            t[fill] = (acc[fill] / cnt[fill, None]).astype(np.uint8); m &= ~fill
    return t


FILL = {k: clean_region(k) for k in SHEET}
STAMPS = {k: flower_stamps(k) for k in ZONES if k != 'rumput_tanah'}


def face_strip(kind):
    """muka tanah di bawah rumput (dari tepi bawah blok besar)"""
    a = SHEET[kind]; FH = 12; cols = []
    for x in range(44, 116):
        al = np.where(a[:96, x, 3] > 0)[0]
        if len(al) == 0: continue
        b = al.max(); cols.append(a[b - FH + 1:b + 1, x])
    return np.stack(cols, 1)          # FH x n x 4


FACE = {k: face_strip(k) for k in ZONES}


def ladder(px, n=7):
    px = px.reshape(-1, 3).astype(float); lum = px @ [0.3, 0.59, 0.11]; o = np.argsort(lum)
    return np.array([px[o[int(q * (len(o) - 1))]] for q in np.linspace(0.03, 0.97, n)]).astype(np.uint8)


LADS = {k: ladder(FILL[k]) for k in SHEET}
BANK = {}
for k in SHEET:
    f = FILL[k]; r = np.random.default_rng(SEED * 5 + len(k)); bank = []
    for _ in range(160):              # potongan 16x16 acak dari blok besar (+cermin) -> isi tidak berulang
        y = int(r.integers(0, f.shape[0] - 16)); x = int(r.integers(0, f.shape[1] - 16))
        q = f[y:y + 16, x:x + 16]
        if k != 'tanah_tua' and r.random() < 0.5: q = q[:, ::-1]      # tanah tua bergaris miring: jangan dicermin
        if k == 'tanah' and r.random() < 0.5: q = q[::-1]
        bank.append(q)
    BANK[k] = np.stack(bank)


# ---------------- noise ----------------
def cnoise(sig, seed, raw=False):
    n = gaussian_filter(np.random.default_rng(seed).standard_normal((ROWS, COLS)), sig if raw else sig * F, mode='wrap')
    return n / (n.std() * 3.4)


def pnoise(sig, seed):
    r = np.random.default_rng(seed); f = 1
    while sig / f >= 8 and f < 16: f *= 2
    hh, ww = -(-H // f), -(-W // f)
    n = gaussian_filter(r.standard_normal((hh, ww)).astype(np.float32), sig / f, mode='wrap')
    if f > 1: n = nzoom(n, f, order=1)[:H, :W]
    return (n / (n.std() * 3.4)).astype(np.float32)


RND = np.random.default_rng(SEED + 99).random((H, W), dtype=np.float32)
def dith(f, thr, band): return f > thr + (RND - 0.5) * 2 * band


# ---------------- sel logis ----------------
belt = G == '#'
BV7 = np.repeat(np.repeat(np.array([list(r) for r in MAP['rows_v7']]) == '#', F, 0), F, 1)
d_belt = distance_transform_edt(~BV7) / F
gates = np.isin(G, list('<>^v'))
spawn = tuple(np.argwhere(G == 'P')[0])
inside = ~belt


def trail(start, goal, length, seed):
    r = np.random.default_rng(seed); cells = []
    y, x = map(float, start); ang = np.arctan2(goal[0] - y, goal[1] - x)
    for i in range(length):
        want = np.arctan2(goal[0] - y, goal[1] - x)
        dang = (want - ang + np.pi) % (2 * np.pi) - np.pi
        dist = np.hypot(goal[0] - y, goal[1] - x)
        ang += np.clip(dang, -0.6, 0.6) * (0.18 if dist > 12 else 0.6) + r.normal(0, 0.12 if dist > 12 else 0.03)
        y += np.sin(ang); x += np.cos(ang)
        iy, ix = int(round(y)), int(round(x)); cells.append((iy, ix))
        if i < length * 0.85 and r.random() < 0.45:
            cells.append((iy + int(abs(np.cos(ang)) > 0.6), ix + int(abs(np.sin(ang)) > 0.6)))
        if np.hypot(goal[0] - y, goal[1] - x) < 1.0: break
    m = np.zeros(G.shape, bool)
    for yy, xx in cells:
        if 0 <= yy < ROWS and 0 <= xx < COLS: m[yy, xx] = True
    return m


def tidy(m, mn=6 * F * F):
    lb, k = label(m)
    if k:
        sz = np.bincount(lb.ravel()); small = sz < mn; small[0] = False; m = m & ~small[lb]
    lb, k = label(~m)
    if k:
        sz = np.bincount(lb.ravel()); small = sz < mn; small[0] = False; m = m | small[lb]
    return m


path = np.zeros(G.shape, bool)
groups = {}
for gy, gx in np.argwhere(gates):
    key = ('h', gy) if gy in (0, ROWS - 1) else ('v', gx)
    groups.setdefault(key, []).append((gy, gx))
for k, pts in enumerate(groups.values()):
    gy, gx = np.mean(pts, 0)
    goal, ln = {'ladang': (spawn, 26 * F), 'hutan': ((ROWS / 2 + 6 * F, COLS * 0.4), 150 * F)}.get(MID, (spawn, 60 * F))
    path |= trail((gy, gx), goal, ln, SEED + 7 * k)
if TERAS:                              # jalan setapak Farm lewat tangga teras
    path[:] = False
    def rc(k):
        yl, fh, ramps, _ = LEDGES[k]
        a, b = min(ramps, key=lambda r: abs(r[0] - spawn[1] / F))
        xc = (a + b + 1) / 2
        return ((yl[int(xc * 32)] + fh / 2) / 16, xc * F)
    segs = [((115 * F, 77.5 * F), spawn), ((58.5 * F, 0), spawn)]
    yl0, fh0, rp0, _ = LEDGES[0]; a0, b0 = rp0[0]; rx = (a0 + b0 + 1) / 2 * F
    ry = (yl0[int(rx * 16)] + fh0) / 16
    segs.append((spawn, (ry + 2 * F, rx)))
    for t in np.linspace(0, 1, 80):                       # jalan lurus menembus celah tebing ke atas bukit
        path[int(round(ry + 2 * F - t * (fh0 / 16 + 8 * F))), int(round(rx + 1.5 * F * max(0, t - 0.7) / 0.3))] = True
    for i, (a_, b_) in enumerate(segs):
        path |= trail(a_, b_, 120 * F, SEED + 31 * i)
path = binary_dilation(path) & inside        # min. 2 sel halus agar tidak hilang saat dihaluskan
JIT = 0.22 * cnoise(0.8, SEED + 9, raw=True)
n1 = cnoise(5.0, SEED + 5) + 0.4 * cnoise(1.8, SEED + 6) + JIT
n2 = cnoise(4.0, SEED + 15) + 0.35 * cnoise(1.2, SEED + 16) + JIT
# natural & tidak dipaksakan: tanah hanya jalan setapak + sedikit bercak (lebih banyak di hutan, tidak di tengah ladang)
patch_thr = {'ladang': 0.80, 'hutan': 0.55, 'danau': 0.70}.get(MID, 0.7)
patches = (n2 > patch_thr) & inside
if MID == 'ladang': patches &= (d_belt < 8) & False
bare = tidy(path | patches)
grass = ~bare
# zona rumput (v7): tiap jenis rumput menguasai wilayahnya, berbaur halus di perbatasan
edge_w = np.clip(1.0 - d_belt / 7.0, 0, 1)
BIAS = {'ladang': dict(rumput_tanah=-.3, hijau_tua=.3, rumput_gelap=.3, rumput_terang=-.08, hijau_bunga=.04, kering=-.7, hijau_cerah=-.6, gelap_pekat=-1.5),
        'hutan': dict(rumput_tanah=-.1, gelap_pekat=.3, hijau_tua=.3, rumput_gelap=.1, rumput_terang=-.3, hijau_bunga=-.3, kering=-.4, hijau_cerah=-.5),
        'danau': dict(rumput_tanah=.05, hijau_tua=.28, rumput_gelap=.25, hijau_bunga=.1, rumput_terang=-.05, kering=-.35, hijau_cerah=-.4, gelap_pekat=-1.5)}[MID]
ZF = np.stack([cnoise(10.0, SEED + 500 + i) + 0.15 * cnoise(2.0, SEED + 520 + i) + BIAS[z]
               + (edge_w * 0.9 if z == 'gelap_pekat' else 0) - (edge_w * 0.3 if z in ('hijau_cerah', 'kering') else 0)
               for i, z in enumerate(ZONES)]).astype(np.float32)
road = tidy(path) if MID != 'ladang' else path
ruin = np.zeros(G.shape, bool)
if MID == 'hutan':                    # reruntuhan batu kecil yang tertutup rumput (hanya di hutan, tidak dipaksakan)
    r_ = np.random.default_rng(SEED + 80); yy_, xx_ = np.mgrid[0:ROWS, 0:COLS]; cand = np.argwhere(inside & (d_belt > 6) & ~bare & (distance_transform_edt(~path) / F > 5))
    for _ in range(3):
        cy, cx = cand[r_.integers(len(cand))]
        ruin |= (np.abs(yy_ - cy) < r_.integers(3, 6)) & (np.abs(xx_ - cx) < r_.integers(4, 8))
    ruin &= inside & ~road
    grass &= ~ruin
STACK = [('tanah_tua', None), ('tanah', road), ('batu_bata', ruin), ('GRASS', grass)]
LAYERS = ['tanah_tua', 'tanah', 'batu_bata'] + ZONES; ID = {k: i for i, k in enumerate(LAYERS)}; BASE = 3

# ---------------- render organik per piksel ----------------
img = np.zeros((H, W, 3), np.uint8)
top = np.zeros((H, W), np.uint8)
inner = np.zeros((H, W), bool)
JPX = pnoise(9, SEED + 300) + 0.5 * pnoise(3, SEED + 301)
SMOOTH = {k: gaussian_filter(c.astype(np.float32), 1.1) - 0.5 for k, c in STACK if c is not None}
VARI = np.random.default_rng(SEED + 400).integers(0, 160, (len(LAYERS), H // 16 + 2, W // 16 + 2))
B, M = 1024, 16
for by in range(0, H, B):
    for bx in range(0, W, B):
        y0, x0 = max(0, by - M), max(0, bx - M); y1, x1 = min(H, by + B + M), min(W, bx + B + M)
        hh, ww = y1 - y0, x1 - x0
        gy = (np.arange(y0, y1, dtype=np.float32) + 0.5) / T - 0.5; gx = (np.arange(x0, x1, dtype=np.float32) + 0.5) / T - 0.5
        GY, GX = np.meshgrid(gy, gx, indexing='ij')
        im = np.zeros((hh, ww, 3), np.uint8); tp = np.zeros((hh, ww), np.uint8); inn = np.zeros((hh, ww), bool)
        jit = JPX[y0:y1, x0:x1]; rd = RND[y0:y1, x0:x1] - 0.5
        q0y, q0x = y0 // 16, x0 // 16; q1y, q1x = -(-y1 // 16), -(-x1 // 16)
        for li, (kind, cells) in enumerate(STACK):
            if cells is None: m = np.ones((hh, ww), bool)
            else:
                v = map_coordinates(SMOOTH[kind], [GY, GX], order=1, mode='nearest')
                spread = {'tanah': 0.40, 'batu_bata': 0.55}.get(kind, 0.06)   # dua tanah & batu: tepi dibaur dither
                v = v + 0.10 * jit + rd * spread
                m = v > 0
            if not m.any(): continue
            vi = VARI[li, q0y:q1y, q0x:q1x]
            def bank_tex(k):
                t = BANK[k][vi].transpose(0, 2, 1, 3, 4).reshape((q1y - q0y) * 16, (q1x - q0x) * 16, 3)
                return t[y0 - q0y * 16:y0 - q0y * 16 + hh, x0 - q0x * 16:x0 - q0x * 16 + ww]
            if kind == 'GRASS':
                zv = np.stack([map_coordinates(ZF[i], [GY, GX], order=1, mode='nearest') for i in range(len(ZONES))])
                zv += 0.06 * jit[None] * np.array([1, -1, .5, -.5, 1, -1, .7, -.7], np.float32)[:, None, None]
                zv += (np.random.default_rng(SEED + 3 * by + bx).random((len(ZONES), hh, ww)) - 0.5) * 0.05   # sambungan dither tipis
                zi = zv.argmax(0).astype(np.uint8); del zv
                tex = np.empty((hh, ww, 3), np.uint8)
                for i, z in enumerate(ZONES):
                    sel = zi == i
                    if sel.any(): tex[sel] = bank_tex(z)[sel]
                im[m] = tex[m]; tp[m] = (BASE + zi)[m]
                lad = np.stack([LADS[z] for z in ZONES])                 # zona x 7 x 3
                # 1) muka tanah di bawah tepi bawah rumput (rumput sedikit terangkat, seperti lembar aslinya)
                taken = m.copy(); FH = 12
                xi = np.arange(x0, x1)
                for d in range(1, FH + 1):
                    sh = np.zeros_like(m); sh[d:] = m[:-d]
                    sel = sh & ~taken
                    if not sel.any(): continue
                    ys, xs = np.nonzero(sel)
                    zz = zi[ys, xs]; row = np.empty((len(ys), 4), np.uint8)
                    for i, z in enumerate(ZONES):
                        q = zz == i
                        if q.any(): row[q] = FACE[z][d - 1, xi[xs[q]] % FACE[z].shape[1]]
                    ok = row[:, 3] > 0
                    im[ys[ok], xs[ok]] = row[ok, :3]; tp[ys[ok], xs[ok]] = BASE + zz[ok]
                    taken[ys[ok], xs[ok]] = True
                sh = np.zeros_like(m); sh[FH + 1:] = m[:-(FH + 1)]
                shadow = sh & ~taken
                im[shadow] = (im[shadow] * 0.6).astype(np.uint8)          # bayangan tipis di bawah muka tanah
                # 2) bibir gelap & helai menjorok di tepi atas/samping
                r1 = m & ~binary_erosion(m, border_value=1)
                q = r1 & (rd > -0.25); im[q] = lad[zi[q], 1]
                ey, ex = np.nonzero(r1)
                rr = np.random.default_rng(SEED + by * 7 + bx)
                pick = rr.random(len(ey)) < 0.30; ey, ex = ey[pick], ex[pick]
                ln = rr.integers(2, 5, len(ey)); lean = rr.choice([-1, 0, 0, 1], len(ey))
                cols = lad[zi[ey, ex], rr.integers(1, 6, len(ey))]
                for k in range(6):
                    sel = ln > k
                    yk = ey[sel] - k; xk = ex[sel] + np.where(k >= ln[sel] - 2, lean[sel], 0)
                    ok = (yk >= 0) & (xk >= 0) & (xk < ww)
                    im[yk[ok], xk[ok]] = cols[sel][ok]; tp[yk[ok], xk[ok]] = BASE + zi[ey[sel][ok], ex[sel][ok]]
                inn = binary_erosion(m, iterations=4, border_value=1) | (inn & ~m)
                continue
            if kind == 'batu_bata':                                      # ubin batu: ulang pola bata utuh
                fb = FILL[kind]; yi = np.arange(y0, y1) % fb.shape[0]; xi = np.arange(x0, x1) % fb.shape[1]
                tex = fb[yi[:, None], xi[None, :]]
            else:
                tex = bank_tex(kind)
            im[m] = tex[m]; tp[m] = ID[kind]
            inn = binary_erosion(m, iterations=4, border_value=1) | (inn & ~m)
            if kind == 'batu_bata':                                      # tepi bata retak: garis gelap tipis
                r1 = m & ~binary_erosion(m, border_value=1)
                im[r1] = LADS[kind][0]
        ry0, rx0 = by - y0, bx - x0; rh, rw = min(B, H - by), min(B, W - bx)
        img[by:by + rh, bx:bx + rw] = im[ry0:ry0 + rh, rx0:rx0 + rw]
        top[by:by + rh, bx:bx + rw] = tp[ry0:ry0 + rh, rx0:rx0 + rw]
        inner[by:by + rh, bx:bx + rw] = inn[ry0:ry0 + rh, rx0:rx0 + rw]
    print('baris', by // B + 1, '/', -(-H // B))


# ---------------- muka tebing & teras (Farm) ----------------
def green(px):
    r, g, b = px[..., 0].astype(int), px[..., 1].astype(int), px[..., 2].astype(int)
    return (g > r + 12) & (g > b + 8)


def face_band(kind, x0=40, x1=120):
    """pita muka batu dari blok besar lembar: beberapa baris rumput menjuntai di atas + batu sampai dasar"""
    a = SHEET[kind]; tops, bots = [], []
    for x in range(x0, x1):
        al = a[:100, x, 3] > 0; rock = al & ~green(a[:100, x])
        ys = np.where(rock)[0]
        ys = ys[ys > 8]
        if len(ys) > 6: tops.append(ys.min()); bots.append(np.where(al)[0].max())
    t0 = int(np.median(tops)) - 8; b0 = int(np.median(bots))
    return a[t0:b0 + 1, x0:x1], 8


def draw_face(yline, height, band, lip, skip_px, li, mid_from=None):
    bh, bw = band.shape[:2]
    top_n, bot_n = lip + 14, 18
    mid = mid_from if mid_from is not None else band[top_n:bh - bot_n]
    if mid.shape[0] < 4: top_n, bot_n = lip + 6, max(4, bh - lip - 14); mid = band[top_n:bh - bot_n]
    if mid.shape[0] < 4: mid = band[lip:]
    xs = np.arange(W); keep = np.ones(W, bool)
    for a, b in skip_px: keep[a:b] = False
    xs = xs[keep]; y0 = yline[xs]
    seg = np.random.default_rng(int(yline[0]) + bw).integers(0, bw, W // 24 + 2)   # potongan acak per 24 px: tidak berulang
    bc = (xs % 24 + seg[xs // 24]) % bw; mc = (xs % 24 + seg[xs // 24] * 3) % mid.shape[1]
    if height <= 0: height = bh
    for d in range(height):
        if d < top_n: px = band[d, bc]
        elif d >= height - bot_n: px = band[bh - (height - d), bc]
        else: px = mid[(d - top_n) % mid.shape[0], mc]
        ys = y0 + d; ok = (px[:, 3] > 0) & (ys >= 0) & (ys < H)
        img[ys[ok], xs[ok]] = px[ok, :3]; top[ys[ok], xs[ok]] = li; inner[ys[ok], xs[ok]] = False
    # bayangan lembut di kaki tebing
    for d in range(1, 12):
        ys = y0 + height - 4 + d; ok = (ys >= 0) & (ys < H)
        f = 0.55 + 0.45 * d / 12
        img[ys[ok], xs[ok]] = (img[ys[ok], xs[ok]] * f).astype(np.uint8)


def draw_ramp(yline, fh, a_px, b_px):
    """lereng tanah di celah teras: tanah menurun (terang di atas, gelap di bawah), anak tangga samar, sisi berbayang"""
    ft = FILL['tanah']; L = LADS['tanah'].astype(np.float32)
    for x in range(a_px, b_px):
        yt = int(yline[x]) + 6; yb = int(yline[x]) + fh - 2
        e = min(x - a_px, b_px - 1 - x)
        for y in range(max(0, yt), min(H, yb)):
            t = (y - yt) / max(1, yb - yt)
            c = ft[y % ft.shape[0], x % ft.shape[1]].astype(np.float32) * (1.0 - 0.22 * t)
            if e < 4: c = c * (0.5 + 0.12 * e)
            img[y, x] = np.clip(c, 0, 255).astype(np.uint8); top[y, x] = ID['tanah']; inner[y, x] = False


if TERAS:
    for k in ('tebing', 'teras_batu', 'batu_kolom'):
        if k not in ID: ID[k] = len(ID)
    for yl, fh, ramps, kind in LEDGES:
        if kind == 'tebing':
            band, lip = face_band(kind)
            col_band, _ = face_band('batu_kolom')
            sk = [(a * 32 + 2, (b + 1) * 32 - 2) for a, b in ramps]
            draw_face(yl, fh, band, lip, sk, ID[kind], mid_from=col_band[10:-10])
            for a, b in ramps: draw_ramp(yl, fh, a * 32 + 2, (b + 1) * 32 - 2)
            continue
        band, lip = face_band(kind)
        course = band.shape[0] - lip
        # dinding teras 2 lapis batu (lapis bawah dulu, lalu lapis atas + rumput menjuntai menutupinya)
        draw_face(yl + lip + course - 10, course, band[lip:], 0, [(a * 32 + 2, (b + 1) * 32 - 2) for a, b in ramps], ID[kind])
        draw_face(yl, lip + course, band, lip, [(a * 32 + 2, (b + 1) * 32 - 2) for a, b in ramps], ID[kind])
        for a, b in ramps: draw_ramp(yl, fh, a * 32 + 2, (b + 1) * 32 - 2)
    # teras lebih tinggi sedikit lebih terang (kesan bukit), dataran puncak paling terang
    lvl = np.zeros(W, np.int32)
    for r0 in range(0, H, 256):
        ys = np.arange(r0, min(H, r0 + 256))[:, None]
        n_above = sum((ys > (yl + fh)[None, :]).astype(np.int32) for yl, fh, _, _ in LEDGES)
        f = (1.0 + 0.07 * (len(LEDGES) - n_above)) * np.ones_like(ys, np.float32)
        img[r0:r0 + 256] = np.clip(img[r0:r0 + 256] * f[..., None], 0, 255).astype(np.uint8)

# ---------------- detail v7 ----------------
def shift_tone(sel, kind, step, amt=0.8):
    L = LADS[kind].astype(int); px = img[sel].astype(int)
    i = np.abs((px @ LUMW // 100)[:, None] - (L @ LUMW // 100)[None]).argmin(1)
    j = np.clip(i + step, 0, len(L) - 1)
    img[sel] = np.clip(px + (L[j] - L[i]) * amt, 0, 255).astype(np.uint8)


yy = np.arange(H)[:, None] // T; xx = np.arange(W)[None, :] // T
near_belt = np.clip(1.0 - gaussian_filter(d_belt, F)[np.clip(yy, 0, ROWS - 1), np.clip(xx, 0, COLS - 1)] / 6.0, 0, 1).astype(np.float32)
for kind in LAYERS:
    on = (top == ID[kind]) & inner
    if not on.any(): continue
    lf = pnoise(52, SEED + 20 + ID[kind]) + 0.35 * pnoise(10, SEED + 30 + ID[kind]) - near_belt * 0.8
    sf = pnoise(60, SEED + 40 + ID[kind]) + 0.35 * pnoise(12, SEED + 50 + ID[kind]) + near_belt * 1.0
    shift_tone(on & dith(lf, 0.60, 0.06), kind, +1, 0.5)
    shift_tone(on & dith(sf, 0.58, 0.06), kind, -1, 0.5)
    del lf, sf


def stamp(s, x, y, allow):
    h, w = s.shape[:2]
    if x < 0 or y < 0 or x + w > W or y + h > H: return False
    a = (s[..., 3] > 0) & allow[y:y + h, x:x + w]
    img[y:y + h, x:x + w][a] = s[..., :3][a]; return True


FDEN = {'ladang': 1 / 1400, 'hutan': 1 / 2600, 'danau': 1 / 1000}[MID]
DENS = {z: {MID: FDEN * (2.5 if z == 'hijau_bunga' else 0.5 if z in ('gelap_pekat', 'hijau_tua') else 1.0)} for z in ZONES}
for kind, dd in DENS.items():
    pool = STAMPS.get(kind)
    if not pool: continue
    on = (top == ID[kind]) & inner
    clust = pnoise(18, SEED + 70 + ID[kind])
    n = int(on.sum() * dd.get(MID, 1 / 1500))
    ys = rng.integers(0, H, n * 8); xs = rng.integers(0, W, n * 8); placed = 0
    for y, x in zip(ys, xs):
        if placed >= n: break
        if not on[y, x] or rng.random() > np.clip(clust[y, x] * 2.4 + 0.1, 0, 1): continue
        s = pool[int(rng.integers(len(pool)))]
        if rng.random() < 0.5: s = s[:, ::-1]
        placed += stamp(s, int(x), int(y), on)
    print('bunga', kind, placed)


def blades(n_per_px, step):
    for kind in ZONES:
        L = LADS[kind]; Ll = L.astype(int) @ LUMW
        on = (top == ID[kind]) & inner
        n = int(on.sum() * n_per_px)
        ys = rng.integers(8, H, n * 2); xs = rng.integers(1, W - 1, n * 2)
        ok = on[ys, xs]; ys, xs = ys[ok][:n], xs[ok][:n]
        ln = rng.integers(2, 5, len(ys)); lean = rng.choice([-1, 0, 0, 0, 1], len(ys))
        i = np.abs((img[ys, xs].astype(int) @ LUMW)[:, None] - Ll[None]).argmin(1)
        col = L[np.clip(i + step, 1, len(L) - 1)]
        for k in range(6):
            m = ln > k
            yk = ys[m] - k; xk = xs[m] + np.where(k >= ln[m] - 2, lean[m], 0)
            keep = on[yk, xk]
            img[yk[keep], xk[keep]] = col[m][keep]


blades(1 / 2500, -1)
blades(1 / 6000, +1)

# ---------------- tema gelap ----------------
GRADE = {'ladang': 0.78, 'hutan': 0.72, 'danau': 0.76}.get(MID, 0.75)
for r0 in range(0, H, 512):
    sl = slice(r0, r0 + 512)
    f = img[sl].astype(np.float32) / 255.0
    lum = (f @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    f = lum + (f - lum) * 0.82
    f = f * GRADE
    f = f * (1 - 0.10 * (1 - lum)) + np.array([0.0, 0.006, 0.03], np.float32) * (1 - lum)
    f = f * (1 - 0.25 * near_belt[sl][..., None])
    img[sl] = (np.clip(f, 0, 1) * 255).astype(np.uint8)

# ---------------- simpan ----------------
out = f'../../assets/lanskap/{MID}'
os.makedirs(out, exist_ok=True)
for f in os.listdir(out):
    if f.startswith('c_'): os.remove(os.path.join(out, f))
IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/lanskap/{mid}/{name}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
'''
nx, ny = -(-WW // CHW), -(-HH // CHW)
for cy in range(ny):
    for cx in range(nx):
        name = f'c_{cx}_{cy}.png'
        blk = img[cy * CHW:(cy + 1) * CHW, cx * CHW:(cx + 1) * CHW]
        Image.fromarray(np.repeat(np.repeat(blk, SK, 0), SK, 1)).save(f'{out}/{name}', optimize=True)
        open(f'{out}/{name}.import', 'w').write(IMPORT.format(mid=MID, name=name))
json.dump({"cols": COLS // F, "rows": ROWS // F, "tile": T, "chunk": CHW, "nx": nx, "ny": ny, "skala": SK}, open(f'{out}/info.json', 'w'))
im = Image.fromarray(img).resize((WW, HH), Image.BOX).convert('RGBA')
d = json.load(open(f'../../data/maps/{MID}_pohon.json')); at = Image.open('../../assets/' + d['atlas']).convert('RGBA')
for t in sorted(d['pohon'] + d['tebang'], key=lambda t: t['y']):
    x0, y0, w, h = d['region'][t['obj']]; sw, sh = max(1, round(w * t['skala'])), max(1, round(h * t['skala']))
    s = at.crop((x0, y0, x0 + w, y0 + h)).resize((sw, sh), Image.LANCZOS)
    if t.get('cermin'): s = s.transpose(Image.FLIP_LEFT_RIGHT)
    im.alpha_composite(s, (int(t['x']) - sw // 2, int(t['y']) - sh))
im.resize((WW // 6, HH // 6), Image.BOX).save(f'{out}/peta_kecil.png', optimize=True)
im.resize((WW // 6, HH // 6), Image.BOX).save(f'pratinjau_v8_{MID}.png')
cyc, cxc = spawn[0] * T, spawn[1] * T
if TERAS: cyc, cxc = int(LEDGES[0][0][61 * 32]) + 60, 61 * 32
Image.fromarray(np.repeat(np.repeat(img[max(0, cyc - 360):cyc + 360, max(0, cxc - 640):cxc + 640], 2, 0), 2, 1)).save(f'pratinjau_v8_{MID}_dekat.png')
print('selesai', W, H, 'potongan', nx, ny)
