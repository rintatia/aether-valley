"""Masukkan flora musim panas (panas/*.png) ke katalog sebagai barang 'Nature' musim Summer (dijual di Shop)."""
import json, shutil
from PIL import Image

NAMES = """1_1_01 Crystal Lantern Tree|1_1_02 Wisteria Shade Tree|1_1_03 Ember Maple Tree|1_1_04 Giant Glow Mushroom|1_1_05 Violet Weeping Willow|1_1_06 Ember Palm
1_2_01 Heartflame Plant|1_2_02 Amethyst Crystal Plant|1_2_03 Shadow Calla|1_2_04 Glowbell|1_2_05 Ember Leaf Bush|1_2_06 Ember Lotus|1_2_07 Sunorb Plant|1_2_08 Violet Bush
1_3_01 Night Roses|1_3_02 Ember Cactus|1_3_03 Orange Lilies|1_3_04 Crystal Agave|1_3_05 Violet Patch|1_3_06 Glowcap Cluster|1_3_07 Rose Bellflower|1_3_08 Yellow Starflowers|1_3_09 Bloodbell Bush|1_3_10 Spirit Orb Vine
1_4_01 Dusk Sunflower|1_4_02 Red Hibiscus|1_4_03 Moon Lily|1_4_04 Ember Tulip|1_4_05 Tiger Lilies|1_4_06 Morning Glory|1_4_07 Wild Lavender|1_4_08 Lavender Bush|1_4_09 Golden Calla|1_4_10 Crimson Bromeliad|1_4_11 White Star Lily|1_4_12 Violet Orb Flower|1_4_13 Purple Lupine
1_5_01 Dusk Grass|1_5_02 Red Fern|1_5_03 Dark Hosta|1_5_04 Plum Mushrooms|1_5_05 Ember Berry Sprout|1_5_06 Night Berries|1_5_07 Shadow Grass|1_5_08 Violet Clover|1_5_09 Ember Blossom|1_5_10 Crimson Grass|1_5_11 Ember Sprigs|1_5_12 Violets|1_5_13 Green Shrub|1_5_14 Candle Reed
2_1_01 Starfire Tree|2_1_02 Flame Maple Tree|2_1_03 Wisteria Willow|2_1_04 Fire Vine|2_1_05 Flame Bush|2_1_06 Blue Bellflower|2_1_07 Blue Glow Mushrooms
2_2_01 Ember Shrub|2_2_02 Ruby Leaf Plant|2_2_03 Violet Bloom|2_2_04 Amber Flowers|2_2_05 Eye Blossoms|2_2_06 Fire Lily|2_2_07 Shadow Bells|2_2_08 Amber Bush|2_2_09 Violet Crystal Lotus|2_2_10 Spotted Mushroom
2_3_01 Red Cap Mushrooms|2_3_02 Toadstool Cluster|2_3_03 Glowing Mushroom|2_3_04 Purple Mushrooms|2_3_05 Blue Mushrooms|2_3_06 Amber Mushrooms|2_3_07 Dark Eye Blossoms|2_3_08 Crimson Crystal Plant|2_3_09 Violet Flowers|2_3_10 Fire Leaf Plant
2_4_01 Orange Flower Bush|2_4_02 Violet Lotus|2_4_03 Red Eye Flower|2_4_04 Rose Buds|2_4_05 Summer Sunflower|2_4_06 Blue Glowbells|2_4_07 Lavender Sprigs|2_4_08 Red Berry Stems|2_4_09 Forget-me-nots|2_4_10 Crimson Star Flower
2_5_01 Pink Blossoms|2_5_02 Shadow Bellvine|2_5_03 Red Cactus|2_5_04 Pumpkin Cactus|2_5_05 Violet Crystal Leaf|2_5_06 Fire Blossoms|2_5_07 Moon Blossom|2_5_08 Red Poppy|2_5_09 Blue Blossoms|2_5_10 Flame Reeds"""
R = '../../'
kat = json.load(open(R + 'data/katalog.json'))
items = kat['items']
for k in [k for k, v in items.items() if v.get('sumber') == 'flora_panas']: del items[k]
n = 0
for part in NAMES.replace('\n', '|').split('|'):
    code, name = part.split(' ', 1)
    iid = 'summer_' + name.lower().replace('-', '_').replace(' ', '_')
    s = Image.open(f'panas/{code}.png'); w, h = s.size
    tree = code.endswith(tuple(f'_1_0{i}' for i in range(1, 7))) and (code.startswith('1_1') or code in ('2_1_01', '2_1_02', '2_1_03'))
    if tree:
        wh = 290.0; harga = 1150; lewat = False; desk = 'A glowing summer tree. Best in Summer.'
    else:
        wh = round(h * 0.42, 1); lewat = wh <= 70; harga = int(60 + wh * 2.2) // 10 * 10
        desk = 'A small plant you can walk through. Best in Summer.' if lewat else 'A glowing summer plant. Best in Summer.'
    ww = round(w * wh / h, 1)
    dst = f'assets/katalog/{iid}.png'
    shutil.copy(f'panas/{code}.png', R + dst)
    items[iid] = {'nama': name, 'kategori': 'Nature', 'musim': 'Summer', 'gambar': 'res://' + dst, 'ukuran': [ww, wh],
                  'tapak': [1, 1], 'lewat': lewat, 'harga': harga, 'kristal': 0, 'desk': desk, 'tumpuk': 99,
                  'ikon': 'res://' + dst, 'ukuran_asli': [ww, wh], 'tapak_asli': [1, 1], 'sumber': 'flora_panas'}
    n += 1
json.dump(kat, open(R + 'data/katalog.json', 'w'), indent=1)
print('flora panas di katalog:', n)
