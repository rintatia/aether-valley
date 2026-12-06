"""v8: panggang lanskap dari 4 tileset dual-grid SpriteCook (sumber_v8/, 4x4 keping 32 px, 15 keping):
  hutan_cahaya (lantai hutan bercahaya), tanah_bara (tanah/jalan), batu_lumut (batu berlumut), air.
- Tileset TIDAK diperkecil: 1 piksel seni = 2 piksel dunia, 1 keping = 2x2 petak peta (detail terlihat).
- Alami, tidak monoton: lantai hutan utama, bercak tanah organik, singkapan batu kecil, air; ditambah gradasi
  nada & warna berlapis (hangat/sejuk, terang/teduh) supaya tidak seperti karpet. Sambungan antar-tileset memakai
  keping tepi asli tileset (dual-grid) -> halus.
- Isi penuh tidak berulang: tiap keping disusun dari 4 seperempat yang diambil acak (geser melingkar + cermin).
- Farm: batas atas = tebing batu (sumber_v8/tebing.png) dengan celah jalan ke peta atas 'bukit' (kosong).
Hasil: potongan 2048 px gambar = 1024 px dunia, info.json "skala": 2, .import VRAM.
Pakai: python3 bake_v8.py <ladang|hutan|danau|bukit>"""
from PIL import Image
import numpy as np, sys, os, json
from collections import deque
from scipy.ndimage import gaussian_filter, zoom as nzoom, distance_transform_edt, label, binary_dilation, \
    binary_opening, binary_closing, binary_fill_holes

MID = sys.argv[1] if len(sys.argv) > 1 else 'ladang'
OPSI = os.environ.get('OPSI', 'D')                 # pilihan penataan (A/B/C)
PRATINJAU = os.environ.get('PRATINJAU', '')         # isi = hanya buat gambar pratinjau ke folder ini
MP = f'../../data/maps/{MID}.json'
SEED = {'ladang': 11, 'hutan': 23, 'danau': 31, 'bukit': 41}.get(MID, 5)
TW = 32                                    # piksel dunia per petak peta
APX = 1                                    # piksel dunia per piksel kanvas
T = 32                                     # keping tileset 32 px = 1 petak peta (ukuran asli, tidak diperkecil)
CT = 64                                    # piksel per sel logis kasar (2x2 petak)
F = 2                                      # petak peta per sel logis kasar
SK = 2; CHW = 1024                         # gambar disimpan 2x dunia

# ---------------- peta 'bukit' (kosong, dibuat sekali) ----------------
if MID == 'bukit' and not os.path.exists(MP):
    R_, C_ = 44, 64; rows = []
    for y in range(R_):
        r = ''.join('#' if (y < 5 or y >= R_ - 4 or x < 5 or x >= C_ - 5) else '.' for x in range(C_)); rows.append(r)
    rows = [list(r) for r in rows]
    for x in range(C_ // 2 - 2, C_ // 2 + 2):
        for y in range(R_ - 4, R_): rows[y][x] = '.'
        rows[R_ - 1][x] = 'v'
    rows[R_ - 7][C_ // 2] = 'P'
    json.dump({"_note": "v8: peta atas Farm (kosong, dari celah tebing). '#' batas, 'v' gerbang ke Farm",
               "nama": "Hill", "chunks": "bukit", "gerbang": {"bawah": "ladang"}, "rows": [''.join(r) for r in rows]},
              open(MP, 'w'), ensure_ascii=False, indent=1)
MAP = json.load(open(MP))
if 'rows_v7' not in MAP: MAP['rows_v7'] = MAP['rows']
G = np.array([list(r) for r in MAP['rows_v7']])
ROWS, COLS = G.shape
PF = f'../../data/maps/{MID}_pohon.json'
POHON = json.load(open(PF)) if os.path.exists(PF) else None

# ---------------- Farm: tebing di batas atas + celah jalan ke 'bukit' ----------------
CLIFF_H = 3                               # baris peta tertutup tebing (mepet batas atas)
OLD_TOP = 9                               # sabuk pohon v7 di atas dibuka jadi lahan
GAP = None
SKF = None   # masker dari sketsa pengguna (Farm)
if MID == 'ladang':
    # ---- Farm dari SKETSA pengguna (tools/lanskap/sketsa/farm_v<N>.png): kolam, jalan, bercak tanah, gerbang ----
    from skimage.morphology import skeletonize
    SKN = os.environ.get('SKETSA', '1')
    sk_im = Image.open(f'sketsa/farm_v{SKN}.png').convert('RGB')
    a_ = np.array(sk_im).astype(int); nw_ = a_.sum(2) < 700; nw_[:, 900:] = False
    ys_, xs_ = np.where(nw_); bx0, by0, bx1, by1 = xs_.min(), ys_.min(), xs_.max() + 1, ys_.max() + 1
    a_ = a_[by0:by1, bx0:bx1]; r_, g_, b_ = a_[..., 0], a_[..., 1], a_[..., 2]
    def togrid(m, thr):
        im_ = Image.fromarray((m * 255).astype(np.uint8)).resize((COLS, ROWS), Image.BOX)
        return np.array(im_) > thr * 255
    w_full = (b_ > r_ + 60) & (b_ > 140)
    d_full = (r_ > 195) & (g_ > 150) & (b_ < 165) & (r_ - b_ > 45)
    belt_s = np.array([list(r) for r in MAP['rows_v7']]) == '#'
    wat_g = gaussian_filter(togrid(binary_fill_holes(w_full), 0.5).astype(float), 1.5) > 0.5
    wat_g = binary_fill_holes(wat_g)
    RAW_D = togrid(d_full, 0.3)
    dirt_g = gaussian_filter(togrid(d_full, 0.4).astype(float), 1.0) > 0.5
    dirt_g &= ~binary_dilation(belt_s, iterations=1)
    for m_ in (wat_g, dirt_g):
        lb2, k2 = label(m_)
        if k2:
            sz2 = np.bincount(lb2.ravel()); sz2[0] = 0; m_ &= (sz2 >= 12)[lb2]
    # jalan (memanjang) vs bercak (bulat): jalan ditipiskan jadi ~3 petak sesuai skala rumah di game
    lb_, k_ = label(dirt_g)
    path_g = np.zeros_like(dirt_g); patch_g = np.zeros_like(dirt_g)
    border = binary_dilation(belt_s, iterations=2)
    for i in range(1, k_ + 1):
        comp = lb_ == i
        ys2, xs2 = np.where(comp); ext = max(np.ptp(ys2), np.ptp(xs2)) + 1
        if (comp & border).any() or ext > 4 * np.sqrt(comp.sum()):
            path_g |= comp
        else:
            patch_g |= comp
    path_g = binary_dilation(skeletonize(path_g), iterations=1)
    # gerbang dari ujung jalan yang menyentuh tepi sketsa
    G = np.array([list(r) for r in MAP['rows_v7']])
    G[np.isin(G, list('<>^vP'))] = '#'
    belt0 = G == '#'
    G[belt0 == False] = '.'
    def carve(cells, ch_):
        for (y, x) in cells: G[y, x] = '.'
    gates_new = {}
    # gerbang mengikuti sketsa: atas di tengah (celah pagar), kiri dekat rumah, bawah di ujung jalan utama
    bot_cells = np.argwhere(path_g & (np.arange(ROWS)[:, None] > ROWS * 0.6))
    gxb = int(np.median(bot_cells[:, 1])) if len(bot_cells) else int(COLS * 0.26)
    gxt, gyl = int(round(COLS * 0.506)), int(round(ROWS * 0.27))
    def depth_top(x): return int(np.argmax(~belt0[:, x]))
    def depth_left(y): return int(np.argmax(~belt0[y]))
    def depth_bot(x): return int(np.argmax(~belt0[::-1, x]))
    dt = depth_top(gxt); G[:dt + 2, gxt - 1:gxt + 2] = '.'; G[0, gxt - 1:gxt + 2] = '^'; path_g[:dt + 7, gxt - 1:gxt + 1] = True
    dl = depth_left(gyl); G[gyl - 1:gyl + 2, :dl + 2] = '.'; G[gyl - 1:gyl + 2, 0] = '<'; path_g[gyl - 1:gyl + 1, :dl + 9] = True
    db = depth_bot(gxb); G[ROWS - db - 2:, gxb - 1:gxb + 2] = '.'; G[-1, gxb - 1:gxb + 2] = 'v'
    col_ = path_g[:, gxb - 2:gxb + 2].any(1); ys_p = np.where(col_ & (np.arange(ROWS) > ROWS * 0.5))[0]
    ylow = int(ys_p.max()) if len(ys_p) else ROWS - db - 1
    path_g[ylow:, gxb - 1:gxb + 1] = True
    gates_new = {'atas': 'bukit', 'kiri': 'hutan', 'bawah': 'danau'}
    MAP['gerbang'] = gates_new
    wat_g &= ~belt0
    G[wat_g] = '~'
    # titik muncul: sel jalan terdekat dari tengah peta
    cand = np.argwhere(path_g & (G == '.'))
    cy, cx = cand[np.argmin(np.hypot(cand[:, 0] - ROWS * 0.45, cand[:, 1] - COLS * 0.35))]
    G[cy, cx] = 'P'
    MAP['rows_v7'] = MAP['rows_v7']
    # dataran tebing di batas atas (godot47 'tebing'): tepi bawah bergelombang lembut, celah di gerbang atas
    rqp = np.random.default_rng(SEED + 1400)
    wavp = gaussian_filter(rqp.standard_normal(COLS), 4.0); wavp = wavp / (np.abs(wavp).max() + 1e-6)
    PLAT = np.zeros(G.shape, bool)
    for x in range(COLS):
        d0 = int(np.argmax(~belt0[:, x])) if (~belt0[:, x]).any() else 0
        if d0 > 9: d0 = 6
        PLAT[:d0 + 3 + int(round(1.5 + 1.5 * wavp[x])), x] = True
    PLAT[:, gxt - 3:gxt + 4] = False
    PLAT &= ~binary_dilation(path_g, iterations=1)
    G[PLAT & (G != '^')] = '#'
    SKF = {'water': wat_g, 'path': path_g & ~wat_g, 'patch': patch_g & ~wat_g & ~belt0, 'plat': PLAT}
    FACEZ = np.zeros(G.shape, bool)
    for x in range(COLS):
        ys_ = np.where(PLAT[:, x])[0]
        if len(ys_): FACEZ[max(0, ys_.max() - 4):ys_.max() + 3, max(0, x - 1):x + 2] = True
    FACEZ[:, gxt - 4:gxt + 5] = True
    if POHON:
        for k3 in ('pohon', 'tebang'):
            POHON[k3] = [t for t in POHON[k3] if not FACEZ[min(ROWS - 1, int(max(0, t['y'] - 2)) // TW), min(COLS - 1, int(t['x']) // TW)]]
    if POHON:   # pohon dibuang dari lorong gerbang & air; celah gerbang lama ditutup pohon
        open_ = (G != '#')
        def ok(t):
            y, x = min(ROWS - 1, int(max(0, t['y'] - 2)) // TW), min(COLS - 1, int(t['x']) // TW)
            return not open_[y, x] or not belt0[y, x]
        for k2 in ('pohon', 'tebang'):
            POHON[k2] = [t for t in POHON[k2] if ok(t) and not (open_ & belt0)[min(ROWS - 1, int(max(0, t['y'] - 2)) // TW), min(COLS - 1, int(t['x']) // TW)]]
        trees = [t for t in POHON['pohon'] if t['obj'] in ('FL01', 'FL02', 'FL03', 'FL04', 'FL05', 'FL06', 'FL07', 'FL08', 'FL09', 'FL10', 'FL11', 'FL12')]
        rq = np.random.default_rng(5)
        filled = np.zeros(G.shape, bool)
        for t in POHON['pohon']: filled[min(ROWS - 1, int(max(0, t['y'] - 2)) // TW), min(COLS - 1, int(t['x']) // TW)] = True
        near = binary_dilation(filled, iterations=2)
        for y, x in np.argwhere((G == '#') & ~near):
            if rq.random() < 0.5 and trees:
                t0 = dict(trees[int(rq.integers(len(trees)))]); t0['x'] = int(x * TW + 16); t0['y'] = int(y * TW + 28)
                POHON['pohon'].append(t0); near |= binary_dilation(np.pad(np.zeros((0, 0)), 0) if False else (np.arange(ROWS)[:, None] == y) & (np.arange(COLS)[None] == x), iterations=2)
# ---------------- grid logis kasar (1 sel = 2x2 petak) ----------------
RC, CC = -(-ROWS // F), -(-COLS // F)
def coarse(m, how='any'):
    p = np.zeros((RC * F, CC * F), bool); p[:ROWS, :COLS] = m
    b = p.reshape(RC, F, CC, F)
    return b.any((1, 3)) if how == 'any' else b.all((1, 3))
def fine(mc):
    return np.repeat(np.repeat(mc, F, 0), F, 1)[:ROWS, :COLS]

belt = G == '#'
beltc = coarse(belt, 'all')
d_belt = distance_transform_edt(~beltc)
yy, xx = np.mgrid[0:RC, 0:CC]
spawn = tuple(np.argwhere(G == 'P')[0])
spc = (spawn[0] // F, spawn[1] // F)
gates = np.isin(G, list('<>^v'))


def cnoise(sig, seed):
    n = gaussian_filter(np.random.default_rng(seed).standard_normal((RC, CC)), sig, mode='wrap')
    return n / (n.std() * 3.4)


def tidy(m, mn=4, smooth=True):
    if smooth:   # bentuk membulat: tanpa tonjolan/lekukan selebar 1 sel (tidak ada pola tangga/plus)
        m = binary_opening(m, structure=np.ones((2, 2))); m = binary_closing(m, structure=np.ones((2, 2)))
        m = binary_opening(m, structure=np.ones((2, 2)))
    for inv in (False, True):
        lb, k = label(~m if inv else m)
        if k:
            sz = np.bincount(lb.ravel()); sm = sz < mn; sm[0] = False
            m = (m | sm[lb]) if inv else (m & ~sm[lb])
    return m


def reach(g, start):
    seen = np.zeros(g.shape, bool); q = deque([start]); seen[start] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = y + dy, x + dx
            if 0 <= a < g.shape[0] and 0 <= b < g.shape[1] and not seen[a, b] and g[a, b] not in '#~':
                seen[a, b] = True; q.append((a, b))
    return seen


# ---------------- air + dermaga batu ----------------
water = np.zeros((RC, CC), bool); pier = np.zeros((RC, CC), bool)
if MID in ('danau', 'hutan'):
    if MID == 'danau':
        cx, cy, rx, ry, mg = CC * 0.5, RC * 0.70, CC * 0.27, RC * 0.16, 2
    elif MID == 'ladang':   # kolam kecil di kiri bawah Farm
        cx, cy, rx, ry, mg = CC * 0.22, RC * 0.74, 5.5, 3.6, 3
    else:
        tp = np.array([[t['x'] / TW / F, t['y'] / TW / F] for t in POHON['tebang']]); best = None
        for y0 in range(6, RC - 6):
            for x0 in range(6, CC - 6):
                if d_belt[y0, x0] < 5 or np.hypot(x0 - CC / 2, y0 - RC / 2) < 9: continue
                n = int((np.hypot((tp[:, 0] - x0) / 4, (tp[:, 1] - y0) / 3) < 1.2).sum())
                if best is None or n < best[0]: best = (n, x0, y0)
        _, cx, cy = best; rx, ry, mg = 4.0, 3.0, 3
    f = np.hypot((xx - cx) / rx, (yy - cy) / ry) + 0.30 * cnoise(max(rx, ry) / 3.0, SEED + 1)
    water = (f < 1.0) & (d_belt > mg)
    water[max(0, spc[0] - 2):spc[0] + 3, max(0, spc[1] - 2):spc[1] + 3] = False
    water = tidy(water, 6)
    lb, k = label(water)
    if k:
        sz = np.bincount(lb.ravel()); sz[0] = 0; water = binary_fill_holes(lb == sz.argmax())
    if False:   # v8: tanpa dermaga di tengah danau
        col = int(round(cx)); top = int(np.argmax(water[:, col]))
        pier[top:top + 5, col] = True; pier[top + 3:top + 5, col - 1:col + 2] = True
        pier &= water; water &= ~pier

# tulis baris peta (air menghalangi, dermaga bisa dilewati)
g = G.copy()
g[fine(water) & (g == '.')] = '~'
g[fine(pier) & np.isin(g, ['.', '~'])] = '='
seen = reach(g, spawn)
for gy, gx_ in np.argwhere(gates): assert seen[gy, gx_], 'gerbang tak terjangkau'
MAP['rows'] = [''.join(r) for r in g]
MAP['_note'] = MAP['_note'].split(' | v8')[0] + {'ladang': " | v8: batas atas = tebing, celah '^' ke bukit",
                                                 'danau': " | v8: '~' danau lebih rendah (tepi tebing kecil)", 'hutan': " | v8: '~' kolam"}.get(MID, '')
if not PRATINJAU: json.dump(MAP, open(MP, 'w'), ensure_ascii=False, indent=1)
if POHON:
    near = binary_dilation(fine(water | pier))
    for k_ in ('pohon', 'tebang'):
        POHON[k_] = [t for t in POHON[k_] if not near[min(ROWS - 1, int(max(0, t['y'] - 2)) // TW), min(COLS - 1, int(t['x']) // TW)]]
    if not PRATINJAU: json.dump(POHON, open(PF, 'w'), ensure_ascii=False, separators=(',', ':'))

# ---------------- jalan setapak berkelok lembut ----------------
def trail(a, b, seed):
    r = np.random.default_rng(seed); m = np.zeros((RC, CC), bool)
    y, x = float(a[0]), float(a[1]); ang = np.arctan2(b[0] - y, b[1] - x)
    for _ in range(600):
        want = np.arctan2(b[0] - y, b[1] - x)
        ang += ((want - ang + np.pi) % (2 * np.pi) - np.pi) * 0.25 + r.normal(0, 0.18)
        y += np.sin(ang) * 0.5; x += np.cos(ang) * 0.5
        iy, ix = int(round(y)), int(round(x))
        if 0 <= iy < RC and 0 <= ix < CC: m[iy, ix] = True
        if np.hypot(b[0] - y, b[1] - x) < 1.0: break
    return m


path = np.zeros((RC, CC), bool)
gp = {}
for gy, gx_ in np.argwhere(gates):
    key = ('h', gy) if gy in (0, ROWS - 1) else ('v', gx_); gp.setdefault(key, []).append((gy // F, gx_ // F))
target = spc
if pier.any():
    pt = np.argwhere(pier); target = (int(pt[:, 0].min()) - 1, int(pt[:, 1].min()))
for i, pts in enumerate(gp.values()):
    gy, gx_ = np.mean(pts, 0)
    if GAP and gy == 0:   # lurus menembus celah tebing dulu
        path[0:CLIFF_H // F + 2, int(gx_)] = True; gy = CLIFF_H // F + 1
    path |= trail((gy, gx_), target, SEED + 13 * i)
if pier.any(): path |= trail(spc, target, SEED + 99)
path = binary_dilation(path, structure=np.array([[0, 0, 0], [0, 1, 1], [0, 0, 0]], bool))
inside = ~beltc & ~water & ~pier
path &= inside

# ---------------- campuran alami ----------------
n1 = cnoise(3, SEED + 5) + 0.45 * cnoise(1.2, SEED + 6)
n2 = cnoise(3, SEED + 7) + 0.35 * cnoise(1.0, SEED + 8)
thr = {'ladang': 0.42, 'hutan': 0.32, 'danau': 0.36, 'bukit': 0.36}[MID]
clear = (n1 > thr) & inside & (d_belt > 1)
shore = binary_dilation(water | pier) & ~water & ~pier & ~beltc
bare = tidy(tidy(clear, 8) | path | shore, 4, smooth=False)
stone = tidy((n2 > {'ladang': 0.72, 'hutan': 0.52, 'danau': 0.66, 'bukit': 0.55}[MID]) & inside & (d_belt > 2) & ~binary_dilation(path, iterations=2), 8) | pier
if MID == 'danau' and pier.any():
    pt = np.argwhere(pier); y0, x0 = int(pt[:, 0].min()), int(pt[:, 1].min())
    stone[max(0, y0 - 2):y0, x0 - 1:x0 + 2] = True
stone &= ~water
ground = ~bare & ~stone
n3 = cnoise(2.5, SEED + 9) + 0.4 * cnoise(1.0, SEED + 10)
edge = tidy((d_belt < 3) & (n3 > -0.05) & inside & ~path, 6)          # tepi berbatu dekat sabuk hutan
road = path.copy()
if OPSI == 'D':    # penataan final: tiap tileset di tempat yang masuk akal, tanpa bercak acak
    def lp(a_, b_, first):
        m = np.zeros((RC, CC), bool); (y0, x0), (y1, x1) = [(int(round(v[0])), int(round(v[1]))) for v in (a_, b_)]
        if first == 'v': m[min(y0, y1):max(y0, y1) + 1, x0] = True; m[y1, min(x0, x1):max(x0, x1) + 1] = True
        else: m[y0, min(x0, x1):max(x0, x1) + 1] = True; m[min(y0, y1):max(y0, y1) + 1, x1] = True
        return m
    road = np.zeros((RC, CC), bool)
    for pts in gp.values():
        gy, gx_ = (int(round(v)) for v in np.mean(pts, 0))
        horiz = gx_ in (0, CC - 1)
        road |= lp((gy, gx_), target, 'h' if horiz else 'v')
    if pier.any(): road |= lp(spc, target, 'v')
    road = binary_dilation(road, structure=np.array([[0, 0, 0], [0, 1, 1], [0, 1, 1]], bool))   # lebar 2 sel (jalan utuh)
    road &= ~water
    wave = cnoise(2.0, SEED + 41)
    talus = np.zeros((RC, CC), bool)
    if GAP:   # kaki tebing: lereng batu gelap berbara, tepi bawah bergelombang lembut
        top_r = CLIFF_H // F
        for x in range(CC):
            depth = 1 + int(round(0.6 + wave[top_r, x] * 2))
            talus[top_r:top_r + max(1, depth), x] = True
        talus = tidy(talus & ~road, 4)
    shore = tidy(binary_dilation(water, iterations=2) & ~water & ~beltc & ~pier, 4)    # tepi air: tanah ungu berlumut
    rim = tidy((d_belt <= 1) & ~beltc & (wave > -0.2) & ~road & ~shore & ~talus, 4)   # bawah naungan pohon: tanah bara
    ruins = np.zeros((RC, CC), bool)
    if MID == 'hutan':   # reruntuhan kuno: 3 lantai batu persegi di tempat lapang
        rg_ = np.random.default_rng(SEED + 80)
        cand = np.argwhere(inside & (d_belt > 4) & ~binary_dilation(road | water, iterations=3))
        for _ in range(3):
            y0, x0 = cand[rg_.integers(len(cand))]; ruins[y0:y0 + 3, x0:x0 + 4] = True
    if MID == 'bukit':   # bukit tinggi: tanah membeku di pinggir
        rim = tidy((d_belt <= 3) & ~beltc & (wave > -0.3) & ~road, 4)
    ground = ~beltc & ~water & ~pier & ~talus & ~shore & ~rim & ~ruins | (beltc & ~rim)
    # lahan terbuka: tanah berumput di sekitar titik muncul Farm (tempat rumah & kebun) / tengah Hill
    clearing = np.zeros((RC, CC), bool)
    if MID in ('ladang', 'bukit'):
        cy0, cx0 = spc if MID == 'ladang' else (RC // 2, CC // 2)
        ry_, rx_ = (RC * 0.26, CC * 0.24) if MID == 'ladang' else (RC * 0.28, CC * 0.30)
        clearing = (np.hypot((yy - cy0) / ry_, (xx - cx0) / rx_) + 0.25 * wave) < 1.0
        clearing = tidy(clearing & ~beltc & ~water & ~talus, 8)
    # pilihan tile alami: lantai hutan hijau (utama), tanah berumput (jalan setapak, lahan terbuka, tepi air,
    # kaki tebing), batu bulat (dermaga), bata gelap (reruntuhan Woodland), air.
    big = tidy((cnoise(7, SEED + 61) + 0.3 * cnoise(2.5, SEED + 62) > 0.12) & ~beltc & ~water & ~road, 12)   # wilayah besar
    out_ = tidy((cnoise(2.2, SEED + 63) > 0.55) & ~beltc & ~water & ~road & ~clearing & (d_belt > 3), 4)    # singkapan kecil, jarang
    PIL_ = os.environ.get('GAYA', 'B')   # dipilih: B Tanah Hangat (paling menyatu & mulus)
    if MID == 'ladang':     # Farm dirancang: simetris, jalan tanah melengkung, bingkai lantai hutan, kolam, dataran tebing
        PIL_ = 'FARM'
        yyc, xxc = yy.astype(float), xx.astype(float)
        cy0, cx0 = spc
        paths = np.zeros((RC, CC), bool)
        for y in range(0, RC):                          # jalan utara-selatan, berkelok lembut (sinus), lebar 2
            if abs(y - cy0) < 3: continue
            off = 1.4 * np.sin(y / 6.0) * min(1.0, abs(y - cy0) / 6.0)
            x = int(round(cx0 + off)); paths[y, x - 1:x + 1] = True
        for x in range(0, cx0 - 2):                    # jalan dari gerbang kiri, berkelok lembut
            off = 1.2 * np.sin(x / 5.0) * min(1.0, x / 6.0) * min(1.0, (cx0 - x) / 6.0)
            y = int(round(cy0 + off)); paths[y - 1:y + 1, x] = True
        plaza = np.hypot((yyc - cy0) / 3.2, (xxc - cx0) / 4.2) < 1.0
        paths = (paths | plaza) & ~beltc & ~water
        wv = cnoise(3.5, SEED + 71)
        frame = (d_belt < 3.2 + 2.2 * wv) & ~beltc        # bingkai lantai hutan bergelombang di semua tepi
        mir = lambda m: m | m[:, ::-1]                      # pola dicerminkan kiri-kanan -> simetris
        pat = np.hypot((yyc - RC * 0.40) / 5.0, (xxc - CC * 0.24) / 7.5) + 0.9 * cnoise(2.2, SEED + 72) + 0.4 * cnoise(1.0, SEED + 73) < 1.0
        meadow = mir(pat) & ~beltc
        green = tidy((frame | meadow) & ~paths & ~water, 6)
        plateau = np.zeros((RC, CC), bool)
        if GAP:
            plateau[:CLIFF_H // F + 1] = True
            for lx, lw, ld in ((CC * 0.14, 6, 2), (CC * 0.33, 4, 1), (CC * 0.67, 4, 1), (CC * 0.86, 6, 2)):   # tonjolan dataran (simetris)
                plateau[CLIFF_H // F + 1:CLIFF_H // F + 1 + ld, int(lx - lw / 2):int(lx + lw / 2)] = True
            plateau[:, GAP[0] // F:GAP[1] // F] = False
        bank = np.zeros((RC, CC), bool)   # tepi kolam sudah dari tileset air
        forest = tidy(frame & ~paths & ~water, 6)                    # bingkai bawah naungan pohon: tanah berakar
        rocks_ = tidy(mir(np.hypot((yyc - RC * 0.40) / 3.5, (xxc - CC * 0.24) / 5.0) + 0.8 * cnoise(2.0, SEED + 74) < 1.0) & ~paths & ~water, 6)
        STACK = [('rumput_zaitun', np.ones((RC, CC), bool)), ('tanah_akar', forest | beltc),
                 ('batu_lumut_hijau', rocks_), ('tanah_kerikil', (paths | bank) & ~plateau), ('air', water), ('dataran', plateau)]
        # ---- taburan flora (ala Stardew): berkelompok, padat di bingkai & padang, jarang di lahan tengah ----
        if POHON is not None and False:
            POHON['pohon'] = [t for t in POHON['pohon'] if not t.get('dekor_v8')]
            rd_ = np.random.default_rng(SEED + 900)
            free = ~beltc & ~water & ~plateau & ~binary_dilation(paths | bank, iterations=1) & ~(np.hypot((yyc - cy0) / 7, (xxc - cx0) / 9) < 1.0)
            clump = cnoise(1.6, SEED + 901)
            dens = np.where(green, 0.95, 0.16) * np.clip(0.5 + clump * 2.0, 0, 1.5)
            SMALL = ['FL28', 'FL29', 'FL30', 'FL31', 'FL32', 'FL33', 'FL34', 'FL35', 'FL36', 'FL37', 'FL38', 'FL39', 'FL40', 'FL41']
            BUSH = ['FL20', 'FL21', 'FL22', 'FL23', 'FL24', 'FL25', 'FL26', 'FL27']
            TREE = ['FL13', 'FL14', 'FL17']
            n_ = 0
            for cy_, cx_ in np.argwhere(free):
                if rd_.random() > dens[cy_, cx_]: continue
                for _ in range(int(rd_.integers(1, 4))):
                    x_ = cx_ * CT + int(rd_.integers(6, CT - 6)); y_ = cy_ * CT + int(rd_.integers(10, CT - 2))
                    r_ = rd_.random()
                    if green[cy_, cx_] and r_ < 0.05 and d_belt[cy_, cx_] < 4:
                        code, sk, wk = TREE[int(rd_.integers(len(TREE)))], rd_.uniform(0.9, 1.15), False
                    elif r_ < 0.30:
                        code, sk, wk = BUSH[int(rd_.integers(len(BUSH)))], rd_.uniform(0.42, 0.55), True
                    else:
                        code, sk, wk = SMALL[int(rd_.integers(len(SMALL)))], rd_.uniform(0.40, 0.55), True
                    e = {'obj': code, 'x': int(x_), 'y': int(y_), 'skala': round(float(sk), 3), 'cermin': bool(rd_.random() < 0.5),
                         's0': round(float(sk), 3), 'dekor_v8': True}
                    if wk: e.update({'goyang': True, 'lewat': True})
                    POHON['pohon'].append(e); n_ += 1
            print('dekor flora', n_)
    if PIL_ == 'FARM': pass
    elif PIL_ == 'A':     # Hutan Ajaib: lantai hutan, jalan tanah pasir, lahan tanah berumput, batu biru berlumut
        STACK = [('tanah_coklat', np.ones((RC, CC), bool)), ('hutan_cahaya', ~beltc & ~road & ~clearing & ~shore & ~talus & ~water | beltc),
                 ('tanah_rumput', clearing & ~road), ('batu_biru', (talus | out_) & ~road), ('tanah_ungu', shore & ~road),
                 ('bata_gelap', ruins), ('air', water)]
    elif PIL_ == 'B':   # Tanah Hangat: tanah berumput luas + padang lantai hutan, jalan bata, kaki tebing batu bara
        plateau = np.zeros((RC, CC), bool)
        if GAP:   # dataran tinggi berumput di batas atas Farm; muka tebing di sisi selatan; celah = jalan naik
            plateau[:CLIFF_H // F + 1] = True
            plateau[:, GAP[0] // F:GAP[1] // F] = False
        STACK_TOP = [('dataran', plateau)] if GAP else []
        STACK = [('tanah_rumput', np.ones((RC, CC), bool)), ('hutan_cahaya', beltc),
                 ('tanah_coklat', talus & ~road),
                 ('bata_terang', road), ('bata_gelap', ruins), ('air', water)] + STACK_TOP
    else:               # C Rawa Senja: lantai hutan, rawa tanah ungu, jalan kayu, batu biru & batu gelap
        STACK = [('tanah_ungu', np.ones((RC, CC), bool)), ('hutan_cahaya', (~big | beltc) & ~road & ~shore & ~talus | beltc),
                 ('batu_biru', talus & ~road), ('batu_gelap', out_ & ~road), ('tanah_coklat', shore & ~road),
                 ('kayu', road), ('bata_gelap', ruins), ('air', water)]
elif OPSI == 'A':     # Jalan Batu: lantai hutan utama, jalan batu, tanah ungu di bercak, batu gelap di tepi
    STACK = [('tanah_ungu', np.ones((RC, CC), bool)), ('batu_gelap', edge & ~road), ('hutan_cahaya', ground & ~edge),
             ('batu_gelap', stone & ~road), ('jalan_batu', road | pier), ('air', water)]
elif OPSI == 'B':   # Bara & Batu Gelap: tanah bara, tepi batu gelap, bercak ungu kecil, pelataran batu di titik muncul
    plaza = np.zeros((RC, CC), bool); plaza[spc[0] - 2:spc[0] + 3, spc[1] - 3:spc[1] + 4] = True; plaza &= inside
    STACK = [('tanah_bara', np.ones((RC, CC), bool)), ('batu_gelap', edge | stone), ('hutan_cahaya', ground & ~edge & ~stone),
             ('tanah_ungu', tidy((n3 > 0.55) & ground & ~edge, 6)), ('jalan_batu', plaza | pier), ('air', water)]
else:               # C Lembah Ungu Beku: tanah ungu dominan, lantai hutan berpetak, batu es, jalan batu
    moss = tidy((n1 > 0.30) & inside & ~road, 8)
    STACK = [('batu_es', np.ones((RC, CC), bool)), ('tanah_ungu', ~edge | road), ('hutan_cahaya', moss & ~edge & ~stone),
             ('batu_es', stone & ~road), ('jalan_batu', road | pier), ('air', water)]

if SKF is not None:     # Farm sesuai sketsa: rumput dataran, kolam lebih rendah (muka tebing di tepi utara), jalan & bercak tanah
    wc = coarse(SKF['water'], 'any') & ~beltc
    dc = np.array(Image.fromarray(((SKF['path'] | SKF['patch']) * 255).astype(np.uint8)).resize((CC, RC), Image.BOX)) > 100
    pc = np.array(Image.fromarray((SKF['patch'] * 255).astype(np.uint8)).resize((CC, RC), Image.BOX)) > 100
    rc_ = np.array(Image.fromarray((SKF['path'] * 255).astype(np.uint8)).resize((CC, RC), Image.BOX)) > 100
    STACK = [('rumput_zaitun', np.ones((RC, CC), bool)), ('air', wc), ('dataran_muka', ~wc),
             ('batu_lumut_hijau', pc & ~wc & ~rc_), ('tanah_coklat', rc_ & ~wc)]
    water = wc
    NEARW = np.kron(binary_dilation(wc), np.ones((CT, CT), bool)).astype(bool)

# ---------------- tileset dual-grid ----------------
LAYOUT = [['0010', '0101', '1011', '0011'], ['1001', '0111', '1111', '1110'],
          ['0100', '1100', '1101', '1010'], ['0000', '0001', '0110', '1000']]
def bits(s): return sum(b << i for i, b in enumerate(int(c) for c in s))
def hmask(m): return ((m & 1) << 1) | ((m & 2) >> 1) | ((m & 4) << 1) | ((m & 8) >> 1)
def vmask(m): return ((m & 1) << 2) | ((m & 4) >> 2) | ((m & 2) << 2) | ((m & 8) >> 2)
VFLIP = {'tanah_bara', 'hutan_cahaya'}
TILES, FULL = {}, {}
VFLIP |= {'rumput_zaitun', 'tanah_kerikil', 'tanah_akar', 'batu_lumut_hijau', 'rumput_dasar', 'tanah_ungu', 'batu_gelap', 'batu_es', 'batu_lava', 'tanah_rumput', 'tanah_coklat', 'batu_biru'}
for kind in dict.fromkeys(k for k, _ in STACK):
    src_ = 'air_b' if (kind == 'air' and MID == 'hutan') else ('dataran' if kind == 'dataran_muka' else kind)   # kolam hutan: tepi batu gelap; danau: tepi tanah
    a = np.array(Image.open(f'sumber_v8/{src_}.png').convert('RGBA'))
    if kind == 'dataran' and MID == 'ladang':   # selaraskan rumput atas tebing dengan rumput zaitun gelap
        a[..., :3] = np.clip(a[..., :3].astype(np.float32) * [0.78, 0.74, 0.62], 0, 255).astype(np.uint8)
    if a.shape[0] // 4 > T: k_ = a.shape[0] // 4 // T; a = a[::k_, ::k_]
    var = {}
    for rr in range(4):
        for cc in range(4):
            m = bits(LAYOUT[rr][cc])
            if m == 0: continue
            t = a[rr * T:(rr + 1) * T, cc * T:(cc + 1) * T]
            var.setdefault(m, []).append(t); var.setdefault(hmask(m), []).append(t[:, ::-1])
            if kind in VFLIP:
                var.setdefault(vmask(m), []).append(t[::-1]); var.setdefault(hmask(vmask(m)), []).append(t[::-1, ::-1])
    FULL[kind] = a[T:2 * T, 2 * T:3 * T]
    if kind in ('rumput_zaitun', 'tanah_kerikil', 'tanah_akar', 'batu_lumut_hijau', 'batu_retak_ungu'):
        # keping tengah sering lebih terang/beda warna -> samakan warnanya dengan bagian dalam keping tepi (tidak ada kotak)
        f_ = FULL[kind].copy().astype(np.float32)
        ref = []
        for m_, lst in var.items():
            if m_ == 15: continue
            t_ = lst[0]; al_ = t_[..., 3] > 0
            from scipy.ndimage import binary_erosion as be_
            inn_ = be_(al_, iterations=6)
            if inn_.any(): ref.append(t_[inn_][:, :3].astype(np.float32))
        ref = np.concatenate(ref)
        mu_r, sd_r = ref.mean(0), ref.std(0) + 1e-3
        px_ = f_[..., :3].reshape(-1, 3); mu_f, sd_f = px_.mean(0), px_.std(0) + 1e-3
        if kind == 'rumput_zaitun': sd_r = sd_f          # rumput: hanya geser warna, jangan tambah kontras
        f_[..., :3] = np.clip((f_[..., :3] - mu_f) / sd_f * sd_r + mu_r, 0, 255)
        FULL[kind] = f_.astype(np.uint8)
    if kind == 'rumput_dasar':   # isi tenang: bercak terang yang berulang dibuang
        f_ = FULL[kind].copy(); c_ = f_[..., :3].astype(int); lum_ = c_ @ [30, 59, 11] // 100
        med = np.median(lum_); br = lum_ > med + 18
        from scipy.ndimage import binary_dilation as bd2
        br = bd2(br, iterations=1)
        g_ = c_[~br].reshape(-1, 3); rr_ = np.random.default_rng(6).integers(0, len(g_), int(br.sum()))
        f_[br, :3] = g_[rr_].astype(np.uint8); FULL[kind] = f_
    if kind == 'dataran':   # rumput dataran bersih: bercak coklat yang berulang dibuang, sisa tekstur rumput saja
        f_ = FULL[kind].copy(); c_ = f_[..., :3].astype(int)
        br = c_[..., 0] > c_[..., 1] * 0.97
        from scipy.ndimage import binary_dilation as bd_
        br = bd_(br, iterations=1)
        g_ = c_[~br].reshape(-1, 3)
        rr_ = np.random.default_rng(5).integers(0, len(g_), int(br.sum()))
        f_[br, :3] = g_[rr_].astype(np.uint8); FULL[kind] = f_
    if kind == 'air':     # isi air bersih (teratai/rumput air dibuang) -> tidak ada bintik hijau berulang
        f_ = FULL[kind].copy(); c_ = f_[..., :3].astype(int)
        g_ = (c_[..., 1] > c_[..., 2] - 5) & (c_[..., 1] > 70)
        base = np.median(c_[~g_].reshape(-1, 3), 0)
        f_[g_, :3] = base.astype(np.uint8); FULL[kind] = f_
    TILES[kind] = var


def interior(kind, rg):
    f = FULL[kind]; h = T // 2
    if kind == 'rumput_zaitun':   # keping utuh + cermin saja (tanpa tambalan kotak)
        t = f[:, ::-1] if rg.random() < 0.5 else f
        return t[::-1] if rg.random() < 0.5 else t
    if kind in ('batu_lumut', 'jalan_batu', 'bata_terang', 'bata_gelap', 'kayu'):
        t = np.roll(np.roll(f, int(rg.integers(0, 2)) * h, 1), int(rg.integers(0, 2)) * h, 0)
        return t[:, ::-1] if rg.random() < 0.5 else t
    out = np.empty_like(f)
    for qy in (0, h):
        for qx in (0, h):
            oy = int(rg.integers(0, 4)) * (T // 4) if kind == 'air' else int(rg.integers(0, T))
            q = np.roll(np.roll(f, -oy, 0), -int(rg.integers(0, T)), 1)[:h, :h]
            if rg.random() < 0.5: q = q[:, ::-1]
            if kind in VFLIP and rg.random() < 0.5: q = q[::-1]
            out[qy:qy + h, qx:qx + h] = q
    return out


AH, AW = RC * CT, CC * CT                  # gambar (piksel dunia)
# Render dual-grid memakai keping tepi ASLI tileset (gaya piksel konsisten) pada grid halus 1 petak.
# Bentuk dari grid kasar dihaluskan ke grid halus -> sudut membulat bertahap, bukan kotak 2x2.
WFC = None; PFC = None
img = np.zeros((AH, AW, 3), np.uint8); layer = np.zeros((AH, AW), np.uint8)
RF, CF = RC * 2, CC * 2
fy = (np.arange(RF) + 0.5) / 2 - 0.5; fx = (np.arange(CF) + 0.5) / 2 - 0.5
FY, FX = np.meshgrid(fy, fx, indexing='ij')
from scipy.ndimage import map_coordinates
jit_f = gaussian_filter(np.random.default_rng(SEED + 88).standard_normal((RF, CF)), 1.2); jit_f /= jit_f.std() * 3.4
for li, (kind, cells) in enumerate(STACK):
    if cells.all(): fc = np.ones((RF, CF), bool)
    else:
        sm = gaussian_filter(cells.astype(np.float32), 0.6, mode='nearest')
        v = map_coordinates(sm, [FY, FX], order=1, mode='nearest')
        if kind not in ('jalan_batu', 'bata_gelap'): v = v + 0.08 * jit_f
        fc = v > 0.5
        lb, k = label(fc)
        if k:
            sz = np.bincount(lb.ravel()); sz[0] = 0; fc &= (sz >= 3)[lb]
        lb, k = label(~fc)
        if k:
            sz = np.bincount(lb.ravel()); sz[0] = 0; fc |= ((sz < 3) & (sz > 0))[lb]
    BIG = kind in ('air', 'dataran', 'dataran_muka')      # kolam: keping 2x (1 keping = 2x2 petak) -> bibir tanah tebal & jelas seperti Stardew
    if BIG: fc = cells.copy()
    TT = T * 2 if BIG else T
    c = np.pad(fc, 1, mode='edge')
    mask = c[:-1, :-1] * 1 + c[:-1, 1:] * 2 + c[1:, :-1] * 4 + c[1:, 1:] * 8
    rg = np.random.default_rng(SEED * 100 + li)
    for vy, vx in np.argwhere(mask > 0):
        m = int(mask[vy, vx])
        t = interior(kind, rg) if m == 15 else TILES[kind][m][int(rg.integers(len(TILES[kind][m])))]
        if BIG: t = np.repeat(np.repeat(t, 2, 0), 2, 1)
        py, px = vy * TT - TT // 2, vx * TT - TT // 2
        y0, x0 = max(py, 0), max(px, 0); y1, x1 = min(py + TT, AH), min(px + TT, AW)
        if y1 <= y0 or x1 <= x0: continue
        sub = t[y0 - py:y1 - py, x0 - px:x1 - px]; a_ = sub[..., 3] > 0
        if kind == 'dataran_muka':   # hanya muka batu tebing (rumputnya diganti rumput dasar)
            sg = sub[..., :3].astype(int); a_ &= (sg[..., 1] <= sg[..., 0] + 6) & ((sg.max(-1) - sg.min(-1)) < 28) & (np.abs(sg[..., 2] - sg[..., 1]) < 22) & NEARW[y0:y1, x0:x1]
        img[y0:y1, x0:x1][a_] = sub[..., :3][a_]; layer[y0:y1, x0:x1][a_] = li
    print('lapisan', kind, int(fc.sum()))
    if kind == 'air': WFC = np.repeat(np.repeat(fc, 2, 0), 2, 1)
    if kind == 'jalan_batu': PFC = fc.copy()


# ---------------- rumpun rumput tinggi (lembar 160x128: blok 3x3, strip tegak/datar, tunggal) ----------------
if SKF is not None and os.path.exists('sumber_v8/g47/peta47.json'):
    # ---- Farm dari 6 lembar Godot-47 (blob 47 keping, 8 tetangga): rumput, tanah, jalan, kolam, semak, tebing ----
    P47 = {k: tuple(v[0]) for k, v in json.load(open('sumber_v8/g47/peta47.json')).items()}
    def sheet47(n):
        a = np.array(Image.open(f'sumber_v8/g47/{n}.png').convert('RGBA'))
        return {key: a[4 + 132 * r:4 + 132 * r + 128:4, 4 + 132 * c:4 + 132 * c + 128:4] for key, (c, r) in P47.items()}
    QP = {}
    def qpool(n):
        """potongan 16x16 isi (tanpa tepi) dari semua keping godot47 + blok besar lembar asli -> isi tidak berulang"""
        if n in QP: return QP[n]
        S_ = sheet47(n); full = S_['11111111'][..., :3].reshape(-1, 3).astype(float)
        mu = full.mean(0); l0 = full @ [.3, .59, .11]; lo, hi = np.percentile(l0, [1, 99])
        srcs = list(S_.values())
        if os.path.exists(f'sumber_v8/g47/{n}_kanvas.png'):   # lembar utuh tanpa sekat: seni bersambung -> banyak jendela 32px alami
            srcs = [np.array(Image.open(f'sumber_v8/g47/{n}_kanvas.png').convert('RGBA'))]
        elif os.path.exists(f'sumber_v8/g47/{n}_asli.png'):
            o = np.array(Image.open(f'sumber_v8/g47/{n}_asli.png').convert('RGBA'))
            srcs.append(o[6:80, 38:122])
        q = []
        for t in srcs:
            for y in range(0, t.shape[0] - 31, 2):
                for x in range(0, t.shape[1] - 31, 2):
                    s_ = t[y:y + 32, x:x + 32]
                    if (s_[..., 3] < 255).any(): continue
                    px = s_[..., :3].reshape(-1, 3).astype(float); l = px @ [.3, .59, .11]
                    if np.abs(px.mean(0) - mu).max() > (5 if n in ('rawa47', 'air47') else 10) or ((l < lo - 8) | (l > hi + 8)).mean() > 0.01: continue
                    q.append(s_)
        QP[n] = q; print('isi', n, len(q)); return q
    def fill_tile(n, rr):
        q = qpool(n); t = q[int(rr.integers(len(q)))]      # jendela 32x32 utuh (struktur tekstur tetap utuh)
        return t[:, ::-1].copy() if rr.random() < 0.5 else t.copy()
    def blob(n, M, flip_full=True):
        S_ = sheet47(n); rr = np.random.default_rng(SEED + hash(n) % 1000)
        R_, C_ = M.shape; Mp = np.pad(M, 1)
        for y, x in np.argwhere(M):
            nb = lambda dy, dx: bool(Mp[y + 1 + dy, x + 1 + dx])
            N_, E_, S2, W_ = nb(-1, 0), nb(0, 1), nb(1, 0), nb(0, -1)
            k_ = ''.join('1' if v else '0' for v in (N_, E_, S2, W_, N_ and W_ and nb(-1, -1), N_ and E_ and nb(-1, 1),
                                                     S2 and E_ and nb(1, 1), S2 and W_ and nb(1, -1)))
            t = S_.get(k_)
            if t is None: continue
            if k_ == '11111111': t = fill_tile(n, rr)
            if W_ and E_ and flip_full and rr.random() < 0.5 and k_[4:] in ('0000', '1111'): t = t[:, ::-1]
            y0, x0 = y * TW, x * TW
            if y0 + 32 > AH or x0 + 32 > AW: continue
            a_ = t[..., 3] > 0
            img[y0:y0 + 32, x0:x0 + 32][a_] = t[..., :3][a_]
    def clean(M, mn=4):
        M = binary_opening(M, structure=np.ones((2, 2)))
        lb_, k_ = label(M)
        if k_:
            sz_ = np.bincount(lb_.ravel()); sz_[0] = 0; M &= (sz_ >= mn)[lb_]
        return M
    # 1) dasar: rumput (keping penuh, dicermin acak)
    rr0 = np.random.default_rng(SEED + 1500)
    for y in range(0, AH, 32):
        for x in range(0, AW, 32):
            t = fill_tile('rumput_gelap47', rr0)
            img[y:y + 32, x:x + 32] = t[:min(32, AH - y), :min(32, AW - x), :3]
    rq = np.random.default_rng(SEED + 1300)
    beltT = G == '#'; dbT = distance_transform_edt(~beltT)
    yyT, xxT = np.mgrid[0:ROWS, 0:COLS]
    nz = gaussian_filter(rq.standard_normal((ROWS, COLS)), 2.4); nz /= nz.std() * 3.4
    nz2 = gaussian_filter(rq.standard_normal((ROWS, COLS)), 1.0); nz2 /= nz2.std() * 3.4
    away = ~binary_dilation(SKF['path'], iterations=2) & ~binary_dilation(SKF['water'], iterations=3) & (G == '.')
    away &= ~((xxT < COLS * 0.34) & (yyT < ROWS * 0.40) & (dbT > 3))
    sp_ = np.argwhere(G == 'P')[0]; away &= np.hypot(yyT - sp_[0], xxT - sp_[1]) > 10
    for gy_, gx_ in np.argwhere(np.isin(G, list('<>^v'))): away &= np.hypot(yyT - gy_, xxT - gx_) > 9
    mead = clean((nz2 + 0.6 * nz > 0.55) & away & ~binary_dilation(SKF['patch'], iterations=2), 6)
    bush = clean(((nz + 0.35 * nz2 + 0.55 * np.clip(1 - dbT / 7.0, 0, 1)) > 0.45) & away & ~binary_dilation(mead, iterations=1)
                 & ~binary_dilation(SKF['patch'], iterations=1), 5)
    PL = SKF['plat']
    face = np.zeros_like(PL)
    for x in range(COLS):
        ys_ = np.where(PL[:, x])[0]
        if len(ys_): face[max(0, ys_.max() - 2):ys_.max() + 1, x] = True
    LK = {'r': clean(SKF['patch'] & ~binary_dilation(SKF['path'])), 'j': SKF['path'] & ~SKF['water'], 'a': SKF['water'],
          'u': bush, 'g': face}
    LUKIS = f'sketsa/lukis_{MID}.json'
    if os.path.exists(LUKIS):   # peta hasil lukisan pengguna (alat lukis peta) menggantikan semua penataan otomatis
        rows_l = json.load(open(LUKIS))['rows']
        LA = np.array([list(r) for r in rows_l])
        LK = {k: (LA == k) for k in 'rjaug'}
        print('pakai lukisan pengguna', LUKIS)
    else:   # simpan penataan awal sebagai titik mulai alat lukis
        LA = np.full(G.shape, '.')
        for k in 'rjaug': LA[LK[k]] = k
        LA[G == '#'] = '#'
        for gy_, gx_ in np.argwhere(np.isin(G, list('<>^v'))): LA[gy_, gx_] = G[gy_, gx_]
        json.dump({'cols': COLS, 'rows': [''.join(r) for r in LA]}, open(f'sketsa/awal_{MID}.json', 'w'))
    blob('rawa47', LK['r'])
    blob('tanah_batu47', LK['j'])
    blob('air47', LK['a'])
    blob('batu_ungu47', LK['u'])
    blob('batu_gelap47', LK['g'])

# ---------------- tebing kecil di tepi danau/kolam: air lebih rendah dari daratan ----------------
if False:   # v8: tepi kolam kini dari tileset air (bibir tanah + buih)
    shb = np.repeat(np.repeat(np.array(Image.open('sumber_v8/tebing.png').convert('RGBA')), 2, 0), 2, 1)
    face = shb[220:256, 64:280]                 # muka batu rendah (36 px)
    side = np.rot90(face[:, :32], 1)            # dinding samping
    lip = face[:10]                              # bibir batu tipis di tepi bawah
    hw = PFC if PFC is not None else np.zeros_like(WFC)
    rgb = np.random.default_rng(SEED + 600)
    def stamp(sp, x, y, flip=False):
        if flip: sp = sp[:, ::-1]
        h, w = sp.shape[:2]; ya, xa = max(0, y), max(0, x); yb, xb = min(AH, y + h), min(AW, x + w)
        if yb <= ya or xb <= xa: return
        sub = sp[ya - y:yb - y, xa - x:xb - x]; a_ = sub[..., 3] > 0
        img[ya:yb, xa:xb][a_] = sub[..., :3][a_]
    RF_, CF_ = WFC.shape
    for fy_, fx_ in np.argwhere(WFC):
        if hw[fy_, fx_]: continue
        x0, y0 = fx_ * T, fy_ * T
        land = lambda dy, dx: 0 <= fy_ + dy < RF_ and 0 <= fx_ + dx < CF_ and not WFC[fy_ + dy, fx_ + dx] and not hw[fy_ + dy, fx_ + dx]
        if land(-1, 0):                          # daratan di utara: muka tebing turun ke air
            ox = int(rgb.integers(0, face.shape[1] - T)); stamp(face[:, ox:ox + T], x0, y0 - 12, bool(rgb.random() < 0.5))
            stamp(face[:, ox:ox + T], x0 - 4, y0 - 12, bool(rgb.random() < 0.5))
        if land(0, -1): stamp(side[:T, :20], x0 - 8, y0 - 6)
        if land(0, 1): stamp(side[:T, :20][:, ::-1], x0 + T - 12, y0 - 6)
        if land(1, 0):
            ox = int(rgb.integers(0, face.shape[1] - T)); stamp(lip[:, ox:ox + T], x0, y0 + T - 6)

# ---------------- riak di pinggir air: buih bergelombang menempel tepi + riak putus-putus agak ke tengah ----------------
if False:   # v8: buih sudah ada di tileset air
    from scipy.ndimage import distance_transform_edt as edt_
    wid = [k for k, _ in STACK].index('air')
    for r0 in range(0, AH, 512):
        y0_, y1_ = max(0, r0 - 24), min(AH, r0 + 512 + 24)
        blk = img[y0_:y1_]
        wm = layer[y0_:y1_] == wid
        if not wm.any(): continue
        # tepi = piksel air yang bersebelahan dengan bukan-air (termasuk muka tebing yang baru digambar di atasnya)
        lum = blk.astype(np.int32) @ np.array([30, 59, 11]) // 100
        wat = wm & (blk[..., 2].astype(int) > blk[..., 0].astype(int) + 40)
        d = edt_(wat)
        YY, XX = np.mgrid[y0_:y1_, 0:AW]
        wav = np.sin(XX / 7.0 + YY / 11.0) + 0.6 * np.sin(XX / 3.1 - YY / 5.3)
        foam = wat & (d >= 1) & (d <= 3.0 + 1.6 * wav)
        ring = wat & (np.abs(d - (9 + 2.5 * wav)) < 1.0) & (np.sin(XX / 4.0 + YY / 9.0) > -0.2)
        ring2 = wat & (np.abs(d - (17 + 3 * wav)) < 0.8) & (np.sin(XX / 5.0 - YY / 7.0) > 0.2)
        c_f = np.array([200, 232, 240], np.float32); c_r = np.array([120, 185, 220], np.float32)
        b = blk.astype(np.float32)
        b[foam] = b[foam] * 0.2 + c_f * 0.8
        b[ring] = b[ring] * 0.3 + c_f * 0.7
        b[ring2] = b[ring2] * 0.45 + c_r * 0.55
        sh = wat & (d >= 2.6 + 0.9 * wav) & (d < 5)          # air sedikit gelap di bawah tepi (kesan dalam)
        b[sh] *= 0.88
        a0 = r0 - y0_; a1 = min(r0 + 512, AH) - y0_
        img[r0:r0 + (a1 - a0)] = np.clip(b[a0:a1], 0, 255).astype(np.uint8)

# ---------------- gradasi alami: terang/teduh + hangat/sejuk berlapis (tidak monoton) ----------------
def pnoise(sig, seed):
    f = 8; h, w = -(-AH // f), -(-AW // f)
    n = gaussian_filter(np.random.default_rng(seed).standard_normal((h, w)).astype(np.float32), sig / f, mode='wrap')
    n = nzoom(n, f, order=1)[:AH, :AW]
    return n / (n.std() * 3.4)


nb = nzoom(np.clip(1 - d_belt / 4.0, 0, 1).astype(np.float32), CT, order=1)[:AH, :AW]
bright = 1.0 + 0.08 * pnoise(220, SEED + 7) + 0.03 * pnoise(60, SEED + 17) - 0.08 * nb
warm = 0.04 * pnoise(280, SEED + 27)               # >0 hangat (jingga), <0 sejuk (ungu-kebiruan)
for r0 in range(0, AH, 512):
    sl = slice(r0, r0 + 512)
    f = img[sl].astype(np.float32) * bright[sl, :, None]
    w = warm[sl, :, None]
    f *= 1.0 + np.concatenate([w, w * 0.25, -w], 2)
    img[sl] = np.clip(f, 0, 255).astype(np.uint8)

# ---------------- tebing Farm ----------------
if False:   # v8: tebing kini dari tileset dataran (SpriteCook)
    sh = np.repeat(np.repeat(np.array(Image.open('sumber_v8/tebing.png').convert('RGBA')), 2, 0), 2, 1)
    block = sh[0:200, 64:256]; colm = sh[0:200, 0:60]; ledge = sh[220:256, 64:280]; rock = sh[212:248, 0:56]
    ch = CLIFF_H * TW // APX                          # tinggi tebing dalam piksel seni
    gx0, gx1 = GAP[0] * TW // APX, GAP[1] * TW // APX
    rg = np.random.default_rng(SEED + 500)
    def put(s, x, y, flip=False):
        if flip: s = s[:, ::-1]
        h, w = s.shape[:2]; ya, xa = max(0, y), max(0, x); yb, xb = min(AH, y + h), min(AW, x + w)
        if yb <= ya or xb <= xa: return
        sub = s[ya - y:yb - y, xa - x:xb - x]; a = sub[..., 3] > 0
        img[ya:yb, xa:xb][a] = sub[..., :3][a]
    # bayangan di kaki tebing
    for d in range(1, 28):
        y = ch - 8 + d
        if y < AH: img[y] = (img[y] * (0.55 + 0.45 * d / 28)).astype(np.uint8)
    bh = block.shape[0]
    # tebing menutup SELURUH bagian atas peta (tidak ada daratan di atasnya yang terpotong);
    # celah = jalan menembus tebing lurus naik keluar layar
    for seg in ((0, gx0), (gx1, AW)):
        for row in range(0, ch + bh, bh - 30):            # lapis bawah dulu digambar terakhir (paling depan)
            pass
        ys = list(range(ch - bh, -bh, -(bh - 40)))[::-1]  # dari atas ke bawah: lapis paling bawah tergambar terakhir
        for k, ybase in enumerate(ys):
            x = seg[0] - int(rg.integers(0, 80))
            shade = 0.80 + 0.20 * (k + 1) / len(ys)
            while x < seg[1]:
                w = block.shape[1]
                s_ = block if x + w <= seg[1] else block[:, :max(1, seg[1] - x)]
                if x < seg[0]: s_ = s_[:, seg[0] - x:]; xx0 = seg[0]
                else: xx0 = x
                sb = np.dstack([(s_[..., :3].astype(np.float32) * shade).astype(np.uint8), s_[..., 3]])
                dy = int(rg.integers(-10, 4)) if ybase == ys[-1] else int(rg.integers(-6, 6))
                put(sb, xx0, ybase + dy, bool(rg.random() < 0.5))
                x += w - int(rg.integers(30, 60))
        for _ in range(max(1, (seg[1] - seg[0]) // 160)):
            xx_ = int(rg.integers(seg[0], max(seg[0] + 1, seg[1] - ledge.shape[1])))
            put(ledge, xx_, ch - ledge.shape[0] + 8, bool(rg.random() < 0.5))
    # dinding celah: tiang batu setinggi tebing di kedua sisi jalan
    for yb_ in range(ch - colm.shape[0], -colm.shape[0], -(colm.shape[0] - 20)):
        put(colm, gx0 - colm.shape[1] + 12, yb_)
        put(colm, gx1 - 12, yb_, True)
    pass   # v8: tanpa bongkah batu lepas

# ---------------- simpan ----------------
if PRATINJAU:
    W, H = COLS * TW, ROWS * TW
    im = Image.fromarray(img[:H, :W])
    cy_, cx_ = spawn[0] * TW, spawn[1] * TW
    if GAP: cy_, cx_ = 9 * TW, GAP[0] * TW
    x0 = min(max(0, cx_ - 640), W - 1280); y0 = min(max(0, cy_ - 300), H - 720)
    im.crop((x0, y0, x0 + 1280, y0 + 720)).save(f'{PRATINJAU}/{MID}_{OPSI}_dekat.png')
    im.resize((W // 5, H // 5), Image.BOX).save(f'{PRATINJAU}/{MID}_{OPSI}.png')
    if SKF is not None:
        wy, wx = np.argwhere(SKF['water']).min(0)
        im.crop((wx * TW - 300, wy * TW - 200, wx * TW + 980, wy * TW + 520)).save(f'{PRATINJAU}/{MID}_{OPSI}_kolam.png')
        im.crop((1900, 0, 3180, 720)).save(f'{PRATINJAU}/{MID}_{OPSI}_atas.png')
    sys.exit(0)
W, H = COLS * TW, ROWS * TW
out_img = np.repeat(np.repeat(img, APX * SK, 0), APX * SK, 1)[:H * SK, :W * SK]
out = f'../../assets/lanskap/{MID}'
os.makedirs(out, exist_ok=True)
for f_ in os.listdir(out):
    if f_.startswith('c_'): os.remove(os.path.join(out, f_))
IMPORT = open('import_vram.txt').read()
nx, ny = -(-W // CHW), -(-H // CHW)
CH = CHW * SK
for cy in range(ny):
    for cx in range(nx):
        name = f'c_{cx}_{cy}.png'
        Image.fromarray(out_img[cy * CH:(cy + 1) * CH, cx * CH:(cx + 1) * CH]).save(f'{out}/{name}', optimize=True)
        open(f'{out}/{name}.import', 'w').write(IMPORT.format(mid=MID, name=name))
json.dump({"cols": COLS, "rows": ROWS, "tile": TW, "chunk": CHW, "nx": nx, "ny": ny, "skala": SK}, open(f'{out}/info.json', 'w'))
im = Image.fromarray(out_img).resize((W, H), Image.BOX).convert('RGBA')
if POHON:
    at = Image.open('../../assets/' + POHON['atlas']).convert('RGBA')
    for t in sorted(POHON['pohon'] + POHON['tebang'], key=lambda t: t['y']):
        x0, y0, w, h = POHON['region'][t['obj']]; sw, sh_ = max(1, round(w * t['skala'])), max(1, round(h * t['skala']))
        s = at.crop((x0, y0, x0 + w, y0 + h)).resize((sw, sh_), Image.LANCZOS)
        if t.get('cermin'): s = s.transpose(Image.FLIP_LEFT_RIGHT)
        im.alpha_composite(s, (int(t['x']) - sw // 2, int(t['y']) - sh_))
im.resize((W // 6, H // 6), Image.BOX).save(f'{out}/peta_kecil.png', optimize=True)
im.resize((W // 6, H // 6), Image.BOX).save(f'pratinjau_v8_{MID}.png')
cy_, cx_ = spawn[0] * TW, spawn[1] * TW
if GAP: cy_, cx_ = 7 * TW, GAP[0] * TW
im.crop((max(0, cx_ - 640), max(0, cy_ - 300), max(0, cx_ - 640) + 1280, max(0, cy_ - 300) + 720)).save(f'pratinjau_v8_{MID}_dekat.png')
print('selesai', W, H, 'potongan', nx, ny)
