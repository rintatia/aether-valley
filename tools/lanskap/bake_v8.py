"""v8: panggang lanskap HANYA dari 4 tileset dual-grid SpriteCook (sumber_v8/, 4x4 keping 32 px, 15 keping):
  hutan_cahaya (tanah utama: lantai hutan gelap berbunga cahaya), tanah_bara (jalan setapak & bercak),
  batu_lumut (lantai batu berlumut: pelataran/dermaga batu/reruntuhan), air (danau & kolam).
Susunan rapi ala Stardew: bentuk mengikuti grid petak (tepi dari keping tileset asli), jalan setapak lurus
berbelok siku, bercak sedikit & besar. Pola tidak berulang: isi penuh (mask 15) disusun dari 4 seperempat
petak yang diambil acak (geser melingkar + cermin), keping tepi dipilih acak dari versi cermin, plus
gradasi nada lembut frekuensi rendah.
Hasil: potongan 2048 px gambar (= 1024 px dunia, diperbesar 2x tanpa blur), info.json "skala": 2, .import VRAM.
Pakai: python3 bake_v8.py <ladang|hutan|danau>"""
from PIL import Image
import numpy as np, sys, os, json
from collections import deque
from scipy.ndimage import gaussian_filter, zoom as nzoom, distance_transform_edt, label, binary_dilation, \
    binary_erosion, binary_opening, binary_closing, binary_fill_holes

MID = sys.argv[1] if len(sys.argv) > 1 else 'ladang'
MAP = json.load(open(f'../../data/maps/{MID}.json'))
if 'rows_v7' not in MAP: MAP['rows_v7'] = MAP['rows']
G = np.array([list(r) for r in MAP['rows_v7']])
ROWS, COLS = G.shape
SEED = {'ladang': 11, 'hutan': 23, 'danau': 31}.get(MID, 5)
T = 32; HT = 16; W, H = COLS * T, ROWS * T
SK = 2; CHW = 1024; CH = CHW * SK


def cnoise(sig, seed):
    n = gaussian_filter(np.random.default_rng(seed).standard_normal((ROWS, COLS)), sig, mode='wrap')
    return n / (n.std() * 3.4)


def tidy(m, mn=6, smooth=True):
    """rapikan: tanpa pulau/lubang kecil, tepi tanpa tonjolan 1 petak"""
    if smooth: m = binary_closing(binary_opening(m), structure=np.ones((2, 2)))
    lb, k = label(m)
    if k:
        sz = np.bincount(lb.ravel()); sm = sz < mn; sm[0] = False; m = m & ~sm[lb]
    lb, k = label(~m)
    if k:
        sz = np.bincount(lb.ravel()); sm = sz < mn; sm[0] = False; m = m | sm[lb]
    return m


belt = G == '#'
d_belt = distance_transform_edt(~belt)
spawn = tuple(np.argwhere(G == 'P')[0])
gates = np.isin(G, list('<>^v'))
yy, xx = np.mgrid[0:ROWS, 0:COLS]


def reach(g, start):
    seen = np.zeros(g.shape, bool); q = deque([start]); seen[start] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = y + dy, x + dx
            if 0 <= a < ROWS and 0 <= b < COLS and not seen[a, b] and g[a, b] not in '#~':
                seen[a, b] = True; q.append((a, b))
    return seen


# ---------------- air (danau besar di Lake, kolam di Woodland) + dermaga batu ----------------
water = np.zeros(G.shape, bool); pier = np.zeros(G.shape, bool)
if MID in ('danau', 'hutan'):
    if MID == 'danau':
        cx, cy, rx, ry, mg = COLS * 0.5, ROWS * 0.70, COLS * 0.27, ROWS * 0.15, 4
    else:
        trees = json.load(open('../../data/maps/hutan_pohon.json'))['tebang']
        tp = np.array([[t['x'] / T, t['y'] / T] for t in trees]); best = None
        for y0 in range(12, ROWS - 12, 2):
            for x0 in range(12, COLS - 12, 2):
                if d_belt[y0, x0] < 10 or np.hypot(x0 - COLS / 2, y0 - ROWS / 2) < 18: continue
                n = int((np.hypot((tp[:, 0] - x0) / 7, (tp[:, 1] - y0) / 5) < 1.2).sum())
                if best is None or n < best[0]: best = (n, x0, y0)
        _, cx, cy = best; rx, ry, mg = 6.5, 4.5, 6
    f = np.hypot((xx - cx) / rx, (yy - cy) / ry) + 0.35 * cnoise(max(rx, ry) / 3.5, SEED + 1)
    water = (f < 1.0) & (d_belt > mg) & (G == '.')
    water[max(0, spawn[0] - 4):spawn[0] + 5, max(0, spawn[1] - 4):spawn[1] + 5] = False
    water = tidy(water, 10)
    lb, k = label(water)
    if k:
        sz = np.bincount(lb.ravel()); sz[0] = 0; water = binary_fill_holes(lb == sz.argmax())
    if MID == 'danau':                      # dermaga batu: dari tepi utara lurus ke tengah danau, ujungnya melebar
        col = int(round(cx)); top = int(np.argmax(water[:, col]))
        pier[top:top + 9, col:col + 2] = True
        pier[top + 6:top + 9, col - 1:col + 3] = True
        pier &= water
        water &= ~pier
    g = G.copy(); g[water] = '~'; g[pier] = '='
    seen = reach(g, spawn)
    for gy, gx in np.argwhere(gates): assert seen[gy, gx], 'gerbang tak terjangkau'
    assert not pier.any() or seen[pier].all(), 'dermaga tak terjangkau'
    MAP['rows'] = [''.join(r) for r in g]
    # flora/pohon yang tertimpa air dibuang
    pf = f'../../data/maps/{MID}_pohon.json'; P = json.load(open(pf))
    near = binary_dilation(water | pier)
    for k_ in ('pohon', 'tebang'):
        P[k_] = [t for t in P[k_] if not near[min(ROWS - 1, int(max(0, t['y'] - 2)) // T), min(COLS - 1, int(t['x']) // T)]]
    json.dump(P, open(pf, 'w'), ensure_ascii=False, separators=(',', ':'))
else:
    MAP['rows'] = MAP['rows_v7']
MAP['_note'] = MAP['_note'].split(' | v8')[0] + (" | v8: '~' air (menghalangi), '=' dermaga batu" if water.any() else '')
json.dump(MAP, open(f'../../data/maps/{MID}.json', 'w'), ensure_ascii=False, indent=1)

# ---------------- jalan setapak rapi: lurus, belok siku, lebar 2 petak ----------------
def lpath(a, b, first='v'):
    m = np.zeros(G.shape, bool); (y0, x0), (y1, x1) = a, b
    if first == 'v':
        m[min(y0, y1):max(y0, y1) + 1, x0:x0 + 2] = True; m[y1:y1 + 2, min(x0, x1):max(x0, x1) + 2] = True
    else:
        m[y0:y0 + 2, min(x0, x1):max(x0, x1) + 1] = True; m[min(y0, y1):max(y0, y1) + 2, x1:x1 + 2] = True
    return m


path = np.zeros(G.shape, bool)
gp = {}
for gy, gx in np.argwhere(gates):
    key = ('h', gy) if gy in (0, ROWS - 1) else ('v', gx); gp.setdefault(key, []).append((gy, gx))
target = spawn
if pier.any():
    pt = np.argwhere(pier); target = (int(pt[:, 0].min()) - 2, int(pt[:, 1].min()))
for (kind, _), pts in gp.items():
    gy, gx = (int(v) for v in np.mean(pts, 0).round())
    if kind == 'h':   # gerbang atas/bawah: turun/naik lurus dulu
        path |= lpath((gy, gx), (target[0], target[1]), 'v')
    else:
        path |= lpath((gy, gx), (target[0], target[1]), 'h')
if pier.any(): path |= lpath(spawn, target, 'v')
path &= ~belt & ~water & ~pier

# ---------------- lapisan ----------------
n1 = cnoise(5, SEED + 5) + 0.3 * cnoise(1.5, SEED + 6)
inside = ~belt & ~water & ~pier
bare_thr = {'ladang': 0.85, 'hutan': 0.55, 'danau': 0.70}[MID]
patches = (n1 > bare_thr) & inside & (d_belt > 2)
if MID == 'ladang': patches &= d_belt < 9                       # tengah Farm tetap lapang untuk bertani
shore = binary_dilation(water | pier) & ~water & ~pier & ~belt
bara = tidy(tidy(patches) | path | shore, smooth=False)
ground = ~bara
stone = pier.copy()
r = np.random.default_rng(SEED + 80)
if MID == 'hutan':                                               # 3 reruntuhan lantai batu persegi
    cand = np.argwhere(inside & (d_belt > 7) & ~binary_dilation(path, iterations=3) & (distance_transform_edt(~water) > 5))
    for _ in range(3):
        y0, x0 = cand[r.integers(len(cand))]; stone[y0:y0 + r.integers(3, 6), x0:x0 + r.integers(4, 7)] = True
if MID == 'danau' and pier.any():                                # pelataran batu di pangkal dermaga
    pt = np.argwhere(pier); y0, x0 = int(pt[:, 0].min()), int(pt[:, 1].min())
    stone[y0 - 3:y0, x0 - 2:x0 + 4] = True
if MID == 'ladang':                                              # pelataran batu kecil di tiap gerbang
    for (kind, _), pts in gp.items():
        gy, gx = (int(v) for v in np.mean(pts, 0).round())
        if kind == 'h': stone[max(0, gy - 3):gy + 4, gx - 2:gx + 4] = True
        else: stone[gy - 2:gy + 4, max(0, gx - 3):gx + 4] = True
stone &= ~water
STACK = [('tanah_bara', np.ones(G.shape, bool)), ('hutan_cahaya', ground & ~stone), ('batu_lumut', stone),
         ('air', water)]

# ---------------- tileset dual-grid ----------------
LAYOUT = [['0010', '0101', '1011', '0011'], ['1001', '0111', '1111', '1110'],
          ['0100', '1100', '1101', '1010'], ['0000', '0001', '0110', '1000']]
def bits(s): return sum(b << i for i, b in enumerate(int(c) for c in s))
def hmask(m): return ((m & 1) << 1) | ((m & 2) >> 1) | ((m & 4) << 1) | ((m & 8) >> 1)
def vmask(m): return ((m & 1) << 2) | ((m & 4) >> 2) | ((m & 2) << 2) | ((m & 8) >> 2)
VFLIP = {'tanah_bara', 'hutan_cahaya'}
TILES, FULL = {}, {}
for kind, _ in STACK:
    a = np.array(Image.open(f'sumber_v8/{kind}.png').convert('RGBA'))
    var = {}
    for rr in range(4):
        for cc in range(4):
            m = bits(LAYOUT[rr][cc])
            if m == 0: continue
            t = a[rr * T:(rr + 1) * T, cc * T:(cc + 1) * T]
            var.setdefault(m, []).append(t); var.setdefault(hmask(m), []).append(t[:, ::-1])
            if kind in VFLIP:
                var.setdefault(vmask(m), []).append(t[::-1]); var.setdefault(hmask(vmask(m)), []).append(t[::-1, ::-1])
    TILES[kind] = var
    FULL[kind] = a[T:2 * T, 2 * T:3 * T]


def interior(kind, rg):
    f = FULL[kind]
    if kind == 'batu_lumut':                # ubin batu: jaga pola ubin, geser per 16 px + cermin
        t = np.roll(np.roll(f, int(rg.integers(0, 2)) * 16, 1), int(rg.integers(0, 2)) * 16, 0)
        return t[:, ::-1] if rg.random() < 0.5 else t
    out = np.empty_like(f)
    for qy in (0, HT):
        for qx in (0, HT):
            oy = int(rg.integers(0, 4)) * 8 if kind == 'air' else int(rg.integers(0, T))
            q = np.roll(np.roll(f, -oy, 0), -int(rg.integers(0, T)), 1)[:HT, :HT]
            if rg.random() < 0.5: q = q[:, ::-1]
            if kind in VFLIP and rg.random() < 0.5: q = q[::-1]
            out[qy:qy + HT, qx:qx + HT] = q
    return out


img = np.zeros((H, W, 3), np.uint8)
for li, (kind, cells) in enumerate(STACK):
    c = np.pad(cells, 1, mode='edge')
    mask = c[:-1, :-1] * 1 + c[:-1, 1:] * 2 + c[1:, :-1] * 4 + c[1:, 1:] * 8
    rg = np.random.default_rng(SEED * 100 + li)
    for vy, vx in np.argwhere(mask > 0):
        m = int(mask[vy, vx])
        t = interior(kind, rg) if m == 15 else TILES[kind][m][int(rg.integers(len(TILES[kind][m])))]
        py, px = vy * T - HT, vx * T - HT
        y0, x0 = max(py, 0), max(px, 0); y1, x1 = min(py + T, H), min(px + T, W)
        if y1 <= y0 or x1 <= x0: continue
        sub = t[y0 - py:y1 - py, x0 - px:x1 - px]; a = sub[..., 3] > 0
        img[y0:y1, x0:x1][a] = sub[..., :3][a]
    print('lapisan', kind, int(cells.sum()))


# ---------------- gradasi nada lembut (memecah kesan berulang), sedikit lebih gelap dekat hutan ----------------
def pnoise(sig, seed):
    f = 8; h, w = -(-H // f), -(-W // f)
    n = gaussian_filter(np.random.default_rng(seed).standard_normal((h, w)).astype(np.float32), sig / f, mode='wrap')
    n = nzoom(n, f, order=1)[:H, :W]
    return n / (n.std() * 3.4)


nb = nzoom(np.clip(1 - d_belt / 6.0, 0, 1).astype(np.float32), T, order=1)[:H, :W]
tone = 1.0 + 0.07 * pnoise(160, SEED + 7) - 0.18 * nb
for r0 in range(0, H, 512):
    img[r0:r0 + 512] = np.clip(img[r0:r0 + 512] * tone[r0:r0 + 512, :, None], 0, 255).astype(np.uint8)

# ---------------- simpan ----------------
out = f'../../assets/lanskap/{MID}'
os.makedirs(out, exist_ok=True)
for f_ in os.listdir(out):
    if f_.startswith('c_'): os.remove(os.path.join(out, f_))
IMPORT = open('import_vram.txt').read()
nx, ny = -(-W // CHW), -(-H // CHW)
for cy in range(ny):
    for cx in range(nx):
        name = f'c_{cx}_{cy}.png'
        blk = img[cy * CHW:(cy + 1) * CHW, cx * CHW:(cx + 1) * CHW]
        Image.fromarray(np.repeat(np.repeat(blk, SK, 0), SK, 1)).save(f'{out}/{name}', optimize=True)
        open(f'{out}/{name}.import', 'w').write(IMPORT.format(mid=MID, name=name))
json.dump({"cols": COLS, "rows": ROWS, "tile": T, "chunk": CHW, "nx": nx, "ny": ny, "skala": SK}, open(f'{out}/info.json', 'w'))
im = Image.fromarray(img).convert('RGBA')
d = json.load(open(f'../../data/maps/{MID}_pohon.json')); at = Image.open('../../assets/' + d['atlas']).convert('RGBA')
for t in sorted(d['pohon'] + d['tebang'], key=lambda t: t['y']):
    x0, y0, w, h = d['region'][t['obj']]; sw, sh = max(1, round(w * t['skala'])), max(1, round(h * t['skala']))
    s = at.crop((x0, y0, x0 + w, y0 + h)).resize((sw, sh), Image.LANCZOS)
    if t.get('cermin'): s = s.transpose(Image.FLIP_LEFT_RIGHT)
    im.alpha_composite(s, (int(t['x']) - sw // 2, int(t['y']) - sh))
im.resize((W // 6, H // 6), Image.BOX).save(f'{out}/peta_kecil.png', optimize=True)
im.resize((W // 6, H // 6), Image.BOX).save(f'pratinjau_v8_{MID}.png')
cyc, cxc = spawn[0] * T, spawn[1] * T
if pier.any(): cyc, cxc = int(np.argwhere(pier)[:, 0].min()) * T, int(np.argwhere(pier)[:, 1].min()) * T
Image.fromarray(np.repeat(np.repeat(img[max(0, cyc - 360):cyc + 360, max(0, cxc - 640):cxc + 640], 2, 0), 2, 1)).save(f'pratinjau_v8_{MID}_dekat.png')
print('selesai', W, H, 'potongan', nx, ny)
