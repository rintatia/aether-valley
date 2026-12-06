"""Aset barang baru (lembar dari pemilik): benih, tahap tanam, panen, ikan, ikan legenda, hasil tebang/rumput,
hasil ternak, alat. Memotong lembar -> assets/... lalu menambah/memperbarui data/katalog.json.
Pakai: python3 aset_baru.py <folder lampiran>   (tanpa folder: hanya memperbarui katalog dari gambar yang sudah ada)"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..') + '/'
CROPS = ['wheat', 'carrot', 'turnip', 'bellflower', 'potato', 'strawberry', 'cabbage', 'radish', 'peas', 'tulip', 'tomato', 'corn',
         'melon', 'blueberry', 'sunflower', 'pumpkin', 'eggplant', 'sweet_potato', 'grape', 'cranberry', 'garlic', 'onion', 'daikon',
         'snowdrop', 'rose', 'lavender', 'apple', 'cherry', 'herbs', 'wildflowers']
FISH = ['Anchovy', 'Pink Snapper', 'Clownfish', 'Angelfish', 'Silver Perch', 'Yellowfin Tuna', 'Flying Fish', 'Moray Eel',
        'Catfish', 'Pufferfish', 'Goldfish', 'Carp', 'Red Snapper', 'Green Wrasse', 'Starry Bass', 'Seahorse',
        'Starry Ray', 'Reef Shark', 'Swordfish', 'Pink Stingray', 'Silver Eel', 'Moon Jellyfish', 'Pink Jellyfish', 'Octopus',
        'Squid', 'Shrimp', 'Lobster', 'Crab', 'Hermit Crab', 'Horseshoe Crab', 'Starfish', 'Sea Urchin',
        'Pearl Oyster', 'Pink Clam', 'Conch Shell', 'Nautilus', 'Abalone', 'Mussel', 'Pink Coral', 'Sea Anemone',
        'Seaweed', 'Sea Grapes', 'Kelp', 'Algae Ball', 'Red Coral', 'Blue Sponge', 'Water Lily', 'Lily Pad',
        'Treasure Chest', 'Old Boot', 'Message in a Bottle', 'Tin Can', 'Old Net', 'Ship Wheel', 'Rusty Anchor', 'Old Skull',
        'Driftwood', 'Sea Crystal', 'Pearl', 'Water Drop', 'Treasure Map', 'Pink Crystal', 'Golden Key', 'Sapphire Ring']
FISH_PRICE = [40, 55, 70, 75, 45, 120, 90, 110, 50, 85, 60, 45, 65, 55, 95, 140, 130, 200, 220, 150, 100, 70, 80, 160,
              90, 60, 180, 110, 95, 150, 70, 85, 120, 90, 80, 160, 140, 50, 100, 90, 10, 20, 15, 12, 60, 70, 40, 15,
              800, 5, 30, 5, 10, 120, 60, 40, 15, 300, 350, 50, 250, 320, 450, 900]
LEGEND = ['Crystal Betta', 'Sakura Koi', 'Angel Goldfish', 'Starlight Fish', 'Frost Fish', 'Royal Clownfish', 'Leaf Fish',
          'Spirit Jelly', 'Lava Fish', 'Spiral Fish', 'Silver Tuna', 'Mossy Fish', 'Lantern Angler', 'Ghost Fish', 'Blossom Puffer',
          'Tidal Whale', 'Lucky Koi', 'Prism Fish', 'Rainbow Fairy Fish', 'Leafy Seahorse', 'Starry Squid', 'King Crab',
          'Star Jellyfish', 'Flower Turtle', 'Mythic Pearl Clam']
TEBANG = [('kayu', 'Wood'), ('papan', 'Plank'), ('ranting', 'Twig'), ('pinus', 'Pinecone'), ('kayu_keras', 'Hardwood'),
          ('serat', 'Fiber'), ('rumput', 'Grass'), ('hay', 'Hay'), ('semanggi', 'Clover'), ('bunga_liar', 'Wildflower Bunch')]
# hasil ternak: id lama dipakai bila ada, sisanya barang baru
TERNAK = ['egg', 'large_egg', 'chicken_leg', 'chicken_breast', 'feather', 'milk', 'cheese', 'beef', 'leather', 'bone',
          'wool', 'fine_wool', 'yarn', 'wool_cloth', 'lamb_chop', 'duck_egg', 'duck_feather', 'duck_leg', 'duck_meat', 'down',
          'goose_egg', 'goose_feather', 'goose_leg', 'goose_meat', 'duck_oil']
TERNAK_BARU = {'chicken_leg': ('Chicken Leg', 80), 'chicken_breast': ('Chicken Breast', 90), 'beef': ('Beef', 200),
               'leather': ('Leather', 150), 'bone': ('Bone', 20), 'wool_cloth': ('Wool Cloth', 250), 'lamb_chop': ('Lamb Chop', 180),
               'duck_feather': ('Duck Feather', 50), 'duck_leg': ('Duck Leg', 90), 'duck_meat': ('Duck Meat', 100),
               'goose_leg': ('Goose Leg', 110), 'goose_meat': ('Goose Meat', 120), 'duck_oil': ('Duck Oil', 150)}
ALAT = ['cangkul', 'sekop', 'arit', 'kapak', 'beliung', 'jaring', 'pancing', 'penyiram', 'pisau', 'pedang']
# tinggi tahap tanam di dunia (piksel dunia; karakter +-81): biji, tunas, tumbuh, matang
TAHAP_H = [14, 24, 40, 48]
TAHAP_W = [18, 26, 30, 31]


def save(im, rel):
    p = ROOT + rel
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)
    return 'res://' + rel


def cut_all(A):
    from potong_lembar import sheet
    global ASLI
    ASLI = A
    import potong_lembar
    potong_lembar.A = A
    S = {}
    for key, fn, r, c in [('benih', 'e9dacc59-image.png', 5, 6), ('panen', 'a323cfac-image.png', 5, 6), ('tumbuh', 'ff3b9111-image.png', 5, 6),
                          ('ikan', '96e4c997-image.png', 8, 8), ('tebang', '2b06cf01-image.png', 2, 5), ('legenda', '362809e5-image.png', 5, 5),
                          ('ternak', '3b5bf77b-image.png', 5, 5), ('alat', 'ccd5352e-image.png', 2, 5), ('tunas', '211edd83-image.png', 5, 6),
                          ('biji', '047629ab-image.png', 5, 6)]:
        S[key] = sheet(fn, r, c)
    for i, c in enumerate(CROPS):
        save(S['benih'][i], 'assets/tani/bibit_%s.png' % c)
        save(S['panen'][i], 'assets/tani/panen_%s.png' % c)
        save(S['biji'][i], 'assets/tani/%s_0.png' % c)
        save(S['tunas'][i], 'assets/tani/%s_1.png' % c)
        save(S['tumbuh'][i], 'assets/tani/%s_2.png' % c)
        save(S['panen'][i], 'assets/tani/%s_matang.png' % c)
    for i, im in enumerate(S['ikan']):
        save(im, 'assets/ikan/ikan_%02d.png' % i)
    for i, im in enumerate(S['legenda']):
        save(im, 'assets/ikan/legenda_%02d.png' % i)
    for i, (k, _) in enumerate(TEBANG):
        save(S['tebang'][i], 'assets/bahan/%s.png' % k)
    save(S['tebang'][0], 'assets/ui/item_kayu.png')
    for i, k in enumerate(TERNAK):
        save(S['ternak'][i], 'assets/produk/%s.png' % k)
    for i, k in enumerate(ALAT):
        save(S['alat'][i], 'assets/ui/alat_%s.png' % k)


def katalog():
    from PIL import Image
    p = ROOT + 'data/katalog.json'
    k = json.load(open(p))
    it = k['items']
    for c in CROPS:
        st = []
        for j, f in enumerate(['%s_0' % c, '%s_1' % c, '%s_2' % c, '%s_matang' % c]):
            w, h = Image.open(ROOT + 'assets/tani/%s.png' % f).size
            kk = min(TAHAP_H[j] / h, TAHAP_W[j] / w)      # muat di satu petak (32 px)
            st.append({"p": 'res://assets/tani/%s.png' % f, "k": round(kk, 4)})
        k['tanaman'][c]['tahap'] = st
    def add(i, nama, kat, ikon, jual, desk, harga=0, tumpuk=99):
        d = it.get(i, {})
        d.update({"nama": nama, "kategori": kat, "ikon": ikon, "harga": harga, "kristal": 0, "jual": jual, "tumpuk": tumpuk,
                  "desk": desk, "tetap": True})
        it[i] = d
    for n, nm in enumerate(FISH):
        kat = 'Fish' if n < 40 else 'Sea Finds'
        add('ikan_%02d' % n, nm, kat, 'res://assets/ikan/ikan_%02d.png' % n, FISH_PRICE[n],
            'Caught with the Fishing Rod at the Lake and the sea (fishing coming soon).' if n < 48 else 'A rare find while fishing (coming soon).')
    for n, nm in enumerate(LEGEND):
        add('legenda_%02d' % n, nm, 'Legendary Fish', 'res://assets/ikan/legenda_%02d.png' % n, 1500 + n * 150,
            'A legendary fish - very rare. Fishing coming soon.', tumpuk=9)
    for kid, nm in TEBANG:
        ik = 'res://assets/bahan/%s.png' % kid
        if kid == 'kayu' or kid == 'hay':
            continue
        info = {'papan': ('Planks cut from wood. Buy at the Shop.', 0, 25),
                'ranting': ('Sometimes drops when you chop a tree with the Axe.', 3, 0),
                'pinus': ('Sometimes drops when you chop a tree with the Axe.', 8, 0),
                'kayu_keras': ('Rare drop when you chop a big tree with the Axe.', 30, 0),
                'serat': ('Drops when you cut wild plants with the Sickle or Knife.', 4, 0),
                'rumput': ('Drops when you cut grass with the Sickle or Knife.', 2, 0),
                'semanggi': ('Sometimes drops when you cut wild plants.', 6, 0),
                'bunga_liar': ('Sometimes drops when you cut wild flowers.', 12, 0)}[kid]
        add(kid, nm, 'Materials', ik, info[1], info[0], harga=info[2], tumpuk=999)
        if info[2] > 0:
            it[kid].pop('jual', None)
    for i, kid in enumerate(TERNAK):
        ik = 'res://assets/produk/%s.png' % kid
        if kid in TERNAK_BARU:
            nm, pr = TERNAK_BARU[kid]
            add(kid, nm, 'Animal Products', ik, pr, 'From your farm animals (meat & leather: butcher coming soon).' if kid not in ('wool_cloth', 'duck_feather') else
                ('Mix 3 Wool in the Guide (Alchemy).' if kid == 'wool_cloth' else 'Dropped by fed adult ducks.'))
        elif kid in it:
            it[kid]['ikon'] = ik
            it[kid].pop('gambar', None) if it[kid].get('kategori') == 'Animal Products' else None
    if not any(r.get('hasil') == 'wool_cloth' for r in k['resep']):
        k['resep'].append({"nama": "Wool Cloth", "hasil": "wool_cloth", "bahan": {"wool": 3}, "desk": "Woven from soft wool.", "nilai": 250})
    json.dump(k, open(p, 'w'), indent=1)
    print('aset baru: ok')


if __name__ == '__main__':
    if len(sys.argv) > 1:
        cut_all(sys.argv[1].rstrip('/') + '/')
    katalog()
