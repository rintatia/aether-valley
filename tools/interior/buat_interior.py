"""Peta interior pixel art: My Room (rumah) & My Glass House (rumah kaca).
Gambar digambar langsung di koordinat dunia (32 px/petak, 1 "piksel seni" = 2 px), satu chunk 1024 px.
Hasil: data/maps/<id>.json (rows: '#' padat, '.' lantai, 'v' pintu ke Farm), assets/lanskap/<id>/c_0_0.png, info.json, peta_kecil.png.
Pakai: python3 buat_interior.py"""
import json, os, random
from PIL import Image, ImageDraw

T = 32
P = 2
ROOT = '../../'


def C(h, a=255):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), a)


def rect(d, x, y, w, h, col):      # dalam piksel seni
    d.rectangle([x * P, y * P, (x + w) * P - 1, (y + h) * P - 1], fill=col)


def box(d, x, y, w, h, fill, edge, hi=None, lo=None):
    rect(d, x, y, w, h, edge)
    rect(d, x + 1, y + 1, w - 2, h - 2, fill)
    if hi:
        rect(d, x + 1, y + 1, w - 2, 1, hi)
    if lo:
        rect(d, x + 1, y + h - 2, w - 2, 1, lo)


def save(mid, nama, img, rows, extra):
    os.makedirs(ROOT + 'assets/lanskap/' + mid, exist_ok=True)
    big = Image.new('RGBA', (1024, 1024), C('#1E1410'))
    big.alpha_composite(img)
    big.convert('RGB').save(ROOT + 'assets/lanskap/%s/c_0_0.png' % mid)
    json.dump({"cols": len(rows[0]), "rows": len(rows), "tile": T, "chunk": 1024, "nx": 1, "ny": 1},
              open(ROOT + 'assets/lanskap/%s/info.json' % mid, 'w'))
    sm = img.copy()
    sm.thumbnail((620, 620), Image.LANCZOS)
    sm.save(ROOT + 'assets/lanskap/%s/peta_kecil.png' % mid)
    data = {"_note": "Interior. Dibuat tools/interior/buat_interior.py", "nama": nama, "chunks": mid,
            "gerbang": {"bawah": "ladang"}, "interior": True, "rows": rows}
    data.update(extra)
    json.dump(data, open(ROOT + 'data/maps/%s.json' % mid, 'w'), indent=1)


def grid(W, H):
    return [['.' for _ in range(W)] for _ in range(H)]


def solid(g, x0, y0, x1, y1):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = '#'


# ======================= My Room =======================
W, H = 24, 14
img = Image.new('RGBA', (W * T, H * T), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
A = W * T // P
B = H * T // P
rnd = random.Random(5)
# lantai papan kayu
FL = [C('#B7794A'), C('#A96D41'), C('#C2855A'), C('#9E643B')]
for row in range(0, B, 8):
    off = (row // 8 % 2) * 20
    for x0 in range(-off, A, 40):
        col = FL[rnd.randrange(4)]
        rect(d, max(0, x0), row, 40, 8, col)
        rect(d, max(0, x0), row + 7, 40, 1, C('#7E4E2C'))
        if x0 > 0:
            rect(d, x0, row, 1, 8, C('#7E4E2C'))
        for k in range(3):
            rect(d, max(0, x0) + rnd.randrange(4, 36), row + rnd.randrange(2, 6), 3, 1, C('#8F5B36'))
# dinding atas (4 petak): kertas dinding bergaris + lis kayu
wall_h = 4 * T // P
rect(d, 0, 0, A, wall_h, C('#F3E2C4'))
for x in range(0, A, 12):
    rect(d, x, 0, 5, wall_h - 18, C('#EBD2AE'))
for x in range(6, A, 24):
    for y in range(6, wall_h - 22, 14):
        rect(d, x, y, 2, 2, C('#E59AA0'))
rect(d, 0, wall_h - 18, A, 16, C('#9A6238'))
rect(d, 0, wall_h - 18, A, 2, C('#C08452'))
rect(d, 0, wall_h - 3, A, 3, C('#5E3A22'))
# dinding sisi & bawah
for x0 in (0, A - 6):
    rect(d, x0, 0, 6, B, C('#6E4528'))
    rect(d, x0 + (4 if x0 == 0 else 0), 0, 2, B, C('#8C5A35'))
rect(d, 0, B - 8, A, 8, C('#6E4528'))
rect(d, 0, B - 8, A, 2, C('#8C5A35'))
# pintu di bawah tengah (2 petak) + keset
dx = (W // 2 - 1) * T // P
rect(d, dx, B - 8, 2 * T // P, 8, C('#3B2416'))
box(d, dx + 2, B - 22, 2 * T // P - 4, 12, C('#8FB24A'), C('#4E6B2A'), C('#A9C866'))
# jendela
for wx in (34, 150):
    box(d, wx, 10, 40, 30, C('#9ED4F2'), C('#7A4A2A'), C('#D6F0FF'))
    rect(d, wx + 19, 11, 2, 28, C('#7A4A2A'))
    rect(d, wx + 1, 24, 38, 2, C('#7A4A2A'))
    rect(d, wx - 3, 40, 46, 4, C('#9A6238'))
# kasur (kiri atas, menempel dinding): 3 petak lebar x 3 petak
bx, by = 1 * T // P + 4, 3 * T // P - 4
box(d, bx, by, 44, 52, C('#C08452'), C('#5E3A22'), C('#D69A66'))                     # rangka
box(d, bx + 3, by + 4, 38, 12, C('#FFF7EE'), C('#B8A58F'), C('#FFFFFF'))             # bantal
box(d, bx + 3, by + 18, 38, 30, C('#E8707A'), C('#9E3E4A'), C('#F79AA2'), C('#C2525E'))  # selimut
for k in range(4):
    rect(d, bx + 6 + k * 9, by + 26, 4, 4, C('#FFD0D6'))
rect(d, bx, by + 48, 44, 6, C('#7E4E2C'))
# karpet tengah
box(d, 92, 66, 92, 52, C('#7FA7D6'), C('#3E5F8A'), C('#A6C6EA'), C('#5D82B0'))
box(d, 98, 72, 80, 40, C('#F4E3B5'), C('#C9A86A'))
box(d, 104, 78, 68, 28, C('#7FA7D6'), C('#5D82B0'))
# meja bundar + kursi (kanan)
box(d, 270, 70, 40, 26, C('#B7794A'), C('#5E3A22'), C('#D69A66'))
rect(d, 286, 96, 8, 14, C('#7E4E2C'))
box(d, 316, 78, 16, 22, C('#C08452'), C('#5E3A22'))
rect(d, 280, 74, 10, 8, C('#F2F2F2'))   # cangkir & piring
rect(d, 296, 76, 8, 5, C('#E8707A'))
# rak buku (kanan atas, menempel dinding)
box(d, 300, 6, 56, 60, C('#8C5A35'), C('#4A2C18'), C('#A87048'))
BK = [C('#D8574F'), C('#2480BE'), C('#4E912F'), C('#E0B83C'), C('#9C8CF0')]
for sh in range(3):
    yy = 10 + sh * 18
    rect(d, 303, yy + 14, 50, 2, C('#4A2C18'))
    xx = 305
    while xx < 348:
        w = rnd.randrange(3, 6)
        rect(d, xx, yy + rnd.randrange(0, 4), w, 14 - rnd.randrange(0, 4), BK[rnd.randrange(5)])
        xx += w + 1
# tanaman pot (kiri bawah) & lampu
box(d, 12, 160, 18, 14, C('#C9693A'), C('#7A3A1E'))
for k, (ox, oy) in enumerate([(14, 146), (20, 140), (8, 150), (24, 150), (18, 152)]):
    box(d, ox, oy, 9, 10, C('#5DA03C'), C('#2F5E22'), C('#7DC155'))
rect(d, 236, 40, 4, 30, C('#5E3A22'))
box(d, 228, 30, 20, 12, C('#FFE08A'), C('#B58A2A'), C('#FFF4C4'))
rows = grid(W, H)
solid(rows, 0, 0, W - 1, 3)                  # dinding atas
for y in range(H):
    rows[y][0] = '#'
    rows[y][W - 1] = '#'
for x in range(W):
    rows[H - 1][x] = '#'
rows[H - 1][W // 2 - 1] = 'v'
rows[H - 1][W // 2] = 'v'
solid(rows, 1, 3, 3, 6)                      # kasur
solid(rows, 8, 3, 11, 4) if False else None
solid(rows, 9, 3, 11, 3)                     # (rak kecil dinding)
solid(rows, 18, 3, 22, 4)                    # rak buku
solid(rows, 17, 4, 20, 6)                    # meja & kursi
solid(rows, 0, 10, 1, 11)                    # pot tanaman
rows_s = [''.join(r) for r in rows]
save('my_room', 'My Room', img, rows_s, {"kasur": [1, 3, 3, 6]})

# ======================= My Glass House =======================
W, H = 26, 16
img = Image.new('RGBA', (W * T, H * T), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
A = W * T // P
B = H * T // P
# lantai batu
for y in range(0, B, 10):
    for x in range(-(y // 10 % 2) * 8, A, 16):
        col = [C('#B9B3A8'), C('#ABA59A'), C('#C6C0B4')][rnd.randrange(3)]
        rect(d, max(0, x), y, 16, 10, col)
        rect(d, max(0, x), y + 9, 16, 1, C('#8E887E'))
        if x > 0:
            rect(d, x, y, 1, 10, C('#8E887E'))
# dinding kaca atas (3 petak) dengan rangka kayu
wh = 3 * T // P
rect(d, 0, 0, A, wh, C('#BFE6F5'))
for x in range(0, A, 26):
    rect(d, x, 0, 3, wh, C('#8C5A35'))
    rect(d, x + 6, 4, 3, wh - 14, C('#E9F8FF'))
rect(d, 0, wh // 2, A, 3, C('#8C5A35'))
rect(d, 0, wh - 6, A, 6, C('#6E4528'))
for x0 in (0, A - 6):
    rect(d, x0, 0, 6, B, C('#8C5A35'))
    rect(d, x0 + 2, 0, 2, B, C('#BFE6F5'))
rect(d, 0, B - 8, A, 8, C('#6E4528'))
dx = (W // 2 - 1) * T // P
rect(d, dx, B - 8, 2 * T // P, 8, C('#3B2416'))
# bedeng tanam (petak tanah olahan) 4 baris x 2 sisi
plots = []
for r in range(3):
    for side in (0, 1):
        x0 = 2 if side == 0 else 15
        y0 = 4 + r * 3
        box(d, x0 * T // P - 2, y0 * T // P - 2, 9 * T // P + 4, T // P * 2 + 4, C('#7A4A2A'), C('#4A2C18'), C('#9A6238'))
        for cx in range(x0, x0 + 9):
            for cy in range(y0, y0 + 2):
                box(d, cx * T // P + 1, cy * T // P + 1, T // P - 2, T // P - 2, C('#5E3B26'), C('#3E2617'), C('#7A5034'))
                for k in range(3):
                    rect(d, cx * T // P + 3, cy * T // P + 4 + k * 4, T // P - 6, 1, C('#3E2617'))
                plots.append([cx, cy])
# pot-pot hias di sudut
for (px, py) in [(12, 8), (382, 8), (12, 212), (382, 212)]:
    box(d, px, py + 10, 14, 12, C('#C9693A'), C('#7A3A1E'))
    for (ox, oy) in [(0, 2), (6, -2), (10, 3)]:
        box(d, px + ox, py + oy, 8, 10, C('#5DA03C'), C('#2F5E22'), C('#7DC155'))
rows = grid(W, H)
solid(rows, 0, 0, W - 1, 2)
for y in range(H):
    rows[y][0] = '#'
    rows[y][W - 1] = '#'
for x in range(W):
    rows[H - 1][x] = '#'
rows[H - 1][W // 2 - 1] = 'v'
rows[H - 1][W // 2] = 'v'
save('glass_house', 'My Glass House', img, [''.join(r) for r in rows], {"plot": plots})
print('ok', len(plots))
