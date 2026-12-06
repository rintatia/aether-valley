"""Harga seimbang + nama tampilan + keterangan. Dijalankan sesudah buat_katalog.py & skala_nyata.py.
Aturan:
- Benih: 20 koin per detik waktu tumbuh (mode Easy) -> 60 dtk = 1.200.  Hasil panen: 1,5x harga benih (tidak dijual di Shop).
- Ternak: makin besar & lama dewasa makin mahal; hasil ternak tidak dijual di Shop (hanya dijual ke Shop).
- Bangunan / rumah: menurut ukuran & fungsi. Dekorasi, pagar, alam: menurut ukuran.
- Semua barang bisa dijual ke Shop: 50% harga beli, dengan mata uang yang sama (koin -> koin, kristal -> kristal)."""
import json, os
SKALA = 0.1
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..') + '/'
NAMA = {'bellflower': 'Violet', 'peas': 'Green Peas', 'melon': 'Watermelon', 'grape': 'Grapes', 'cranberry': 'Red Currants',
        'daikon': 'Daikon Radish', 'cherry': 'Cherries', 'herbs': 'Leafy Greens'}
GROW = {"wheat": 60, "carrot": 60, "turnip": 60, "bellflower": 60, "potato": 60, "strawberry": 60, "cabbage": 60, "radish": 60,
        "peas": 60, "tulip": 75, "tomato": 60, "corn": 60, "melon": 60, "blueberry": 60, "sunflower": 75, "pumpkin": 60,
        "eggplant": 60, "sweet_potato": 60, "grape": 75, "cranberry": 75, "garlic": 75, "onion": 75, "daikon": 75, "snowdrop": 75,
        "rose": 75, "lavender": 75, "apple": 90, "cherry": 90, "herbs": 75, "wildflowers": 75}
ADULT = {"cow": 105, "chicken": 90, "duck": 90, "sheep": 105, "goose": 90}
HEWAN = {'cow': 60000, 'chicken': 15000, 'duck': 18000, 'sheep': 40000, 'goose': 25000}
PRODUK = {'small_milk': 900, 'milk': 1500, 'milk_pail': 3500, 'cheese': 4500, 'butter': 4000, 'egg': 600, 'brown_egg': 650,
          'large_egg': 1000, 'golden_egg': 12000, 'feather': 400, 'duck_egg': 800, 'goose_egg': 1200, 'quail_egg': 700,
          'goose_feather': 600, 'down': 1500, 'wool': 2000, 'fine_wool': 4500, 'yarn': 5000, 'goat_milk': 1800, 'goat_cheese': 5000}
BANGUNAN = {  # koin (kristal untuk bangunan istimewa)
    'cottage': (500000, 0), 'farmhouse': (1500000, 0), 'manor': (0, 50000),
    'windmill': (0, 25000), 'greenhouse': (0, 30000), 'silo': (900000, 0), 'big_barn': (1800000, 0), 'cow_barn': (1000000, 0),
    'stable': (800000, 0), 'storehouse': (600000, 0), 'kitchen_hut': (500000, 0), 'blacksmith': (900000, 0),
    'root_cellar': (300000, 0), 'well': (150000, 0), 'chicken_coop': (120000, 0), 'duck_house': (120000, 0), 'goose_house': (150000, 0)}


def by_size(it, per_px, lo, hi, step=100):
    w, h = it.get('ukuran', [32, 32])
    v = per_px * (float(w) * float(h)) ** 0.5
    return int(max(lo, min(hi, round(v / step) * step)))


def main():
    p = ROOT + 'data/katalog.json'
    k = json.load(open(p))
    it = k['items']
    for c, t in k['tanaman'].items():
        nm = NAMA.get(c, t['nama'])
        t['nama'] = nm
        seed = 20 * GROW.get(c, 60)
        sell = round(seed * 1.5)
        t['jual'] = sell
        if 'bibit_' + c in it:
            it['bibit_' + c].update({'nama': nm + ' Seeds', 'harga': seed, 'kristal': 0,
                'desk': 'Sow on tilled soil and keep it watered. Ready in %d:%02d (Easy). Buy at the Shop.' % divmod(GROW.get(c, 60), 60)})
        if c in it:
            it[c].update({'nama': nm, 'harga': 0, 'kristal': 0, 'jual': sell,
                'desk': 'Harvested from %s Seeds on the Farm. Sell it at the Shop or cook with it.' % nm})
    for a, price in HEWAN.items():
        i = 'ternak_' + a
        if i in it:
            it[i].update({'harga': price, 'kristal': 0})
        if a in k['ternak']:
            k['ternak'][a]['dewasa_detik'] = ADULT[a]
    for i, v in PRODUK.items():
        if i in it:
            it[i].update({'harga': 0, 'kristal': 0, 'jual': v})
    for i, (co, kr) in BANGUNAN.items():
        if i in it:
            it[i].update({'harga': co, 'kristal': kr})
    for i, v in it.items():
        kat = v.get('kategori')
        if kat == 'Decor':
            v.update({'harga': by_size(v, 160, 1500, 40000), 'kristal': 0})
        elif kat == 'Fences':
            v.update({'harga': by_size(v, 35, 500, 3000, 50), 'kristal': 0})
        elif kat == 'Nature':
            h = float(v.get('ukuran', [32, 32])[1])
            v.update({'harga': by_size(v, 40 if h > 150 else 35, 300, 25000, 50), 'kristal': 0})
    # resep: nilai jual = 1,5x jumlah nilai bahan
    for r in k['resep']:
        tot = 0
        for b, n in r['bahan'].items():
            tot += n * int(it.get(b, {}).get('jual', 0) or k['tanaman'].get(b, {}).get('jual', 0) or 500)
        r['nilai'] = int(round(tot * 1.5 / 50) * 50)
        h = r.get('hasil', '')
        if h in it:
            it[h]['jual'] = max(int(it[h].get('jual', 0) or 0), r['nilai'])
    # semua harga 1/10 (murah tapi tetap seimbang satu sama lain)
    def murah(v):
        v = v * SKALA
        return int(max(5, round(v / 10.0) * 10 if v >= 50 else round(v / 5.0) * 5))
    for v in it.values():
        if v.get('tetap'):
            continue
        for f in ('harga', 'kristal', 'jual'):
            if int(v.get(f, 0) or 0) > 0:
                v[f] = murah(int(v[f]))
    for t in k['tanaman'].values():
        t['jual'] = murah(int(t['jual']))
    for r in k['resep']:
        r['nilai'] = murah(int(r.get('nilai', 0)))
    json.dump(k, open(p, 'w'), indent=1)
    print('harga: ok')


if __name__ == '__main__':
    main()
