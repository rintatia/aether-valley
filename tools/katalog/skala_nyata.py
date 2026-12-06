"""Skala nyata: tinggi benda di dunia dibandingkan karakter (tinggi karakter P = 81 unit = +-1,7 m).
Mengubah 'ukuran' (dan 'tapak' bangunan sesuai lebar baru) di data/katalog.json. Aman dijalankan ulang
(memakai 'ukuran_asli' sebagai dasar)."""
import json, math, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..') + '/'
P = 81.0
# bangunan & rumah: kelipatan tinggi karakter
BANGUNAN = {
    'cottage': 3.5, 'farmhouse': 4.2, 'manor': 5.0,
    'windmill': 7.0, 'silo': 7.0, 'big_barn': 5.0, 'greenhouse': 3.2, 'kitchen_hut': 3.2, 'blacksmith': 3.6,
    'storehouse': 3.4, 'stable': 3.2, 'cow_barn': 4.0, 'root_cellar': 2.0, 'well': 1.5,
    'chicken_coop': 1.6, 'duck_house': 1.4, 'goose_house': 1.6,
}
DEKOR = {'scarecrow': 1.1, 'vine_lantern_post': 1.35, 'twin_lantern_post': 1.35, 'arrow_signpost': 0.9, 'arrow_sign_board': 0.9}
POHON_KECIL = ['young_tree', 'small_pine', 'young_snowy_pine']               # +-3x karakter
ANAKAN = ['sapling', 'small_maple', 'maple_sapling', 'red_sapling', 'small_snowy_pine']   # +-1,5x
POHON_KATA = ['tree', 'pine', 'birch', 'oak', 'maple']
BUNGA_KATA = ['tulip', 'daisies', 'dandelions', 'crocus', 'bluebells', 'lily', 'clover', 'fern', 'grass', 'marigolds', 'asters',
              'snowdrops', 'hellebores', 'toadstool', 'mushroom', 'acorns', 'tuft', 'sprig']


def target_h(i, it, h):
    if i in BANGUNAN:
        return BANGUNAN[i] * P
    if i in DEKOR:
        return DEKOR[i] * P
    if it.get('kategori') != 'Nature':
        return None
    if i in ANAKAN:
        return 1.5 * P
    if i in POHON_KECIL:
        return 2.2 * P
    if any(k in i for k in POHON_KATA) and 'log' not in i and 'stump' not in i and 'twig' not in i and 'branch' not in i:
        return 4.0 * P * min(1.1, h / 112.0)          # pohon besar +-4x karakter (variasi bentuk tetap)
    if any(k in i for k in BUNGA_KATA) and 'log' not in i and 'patch' not in i:
        return h * 0.55                                # bunga, rumput, jamur: setinggi lutut
    return None


def main():
    p = ROOT + 'data/katalog.json'
    k = json.load(open(p))
    n = 0
    for i, it in k['items'].items():
        if 'ukuran' not in it:
            continue
        base = it.setdefault('ukuran_asli', list(it['ukuran']))
        it.setdefault('tapak_asli', list(it.get('tapak', [1, 1])))
        w, h = float(base[0]), float(base[1])
        th = target_h(i, it, h)
        if th is None:
            it['ukuran'] = list(base)
            it['tapak'] = list(it['tapak_asli'])
            continue
        f = th / h
        it['ukuran'] = [round(w * f, 1), round(th, 1)]
        if i in BANGUNAN:
            tx, ty = it['tapak_asli']
            it['tapak'] = [max(1, round(tx * f)), max(1, round(ty * f))]
        else:
            it['tapak'] = list(it['tapak_asli'])
        n += 1
    json.dump(k, open(p, 'w'), indent=1)
    print('skala nyata:', n, 'benda')


if __name__ == '__main__':
    main()
