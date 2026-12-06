"""v8: SEMUA flora v7 diganti flora gelap bercahaya (panas/*.png). Atlas v8 = sprite baru + tunggul/kayu/batu
(FL15/16/18/19/42/43/44, benda kayu & batu, bukan tanaman). Kode FL.. tetap (tapak/penghalang/tebang tetap jalan).
---
Atlas flora musim panas: atlas musim semi + sprite panas (panas/*.png) ditambahkan di bawahnya.
Tiap kode FL.. musim semi dipetakan ke sprite panas yang perannya sama (pohon->pohon, semak->semak, bunga->bunga,
rumput->rumput); tinggi disamakan dengan sprite semi agar skala & tapak di peta tetap benar.
Tunggul/kayu/batu tetap sama. Hasil: assets/flora/atlas_flora_panas.png + 'atlas_panas'/'region_panas' di data/maps/*_pohon.json"""
import json
from PIL import Image

MAP = {'FL01': '1_1_02', 'FL02': '2_1_01', 'FL03': '1_1_03', 'FL04': '1_1_01', 'FL05': '2_1_02', 'FL06': '1_1_05',
       'FL07': '2_1_03', 'FL08': '1_1_06', 'FL09': '1_1_04', 'FL10': '1_1_03', 'FL11': '2_1_01', 'FL12': '1_1_05',
       'FL13': '2_1_04', 'FL14': '2_1_05', 'FL17': '1_2_02',
       'FL20': '1_2_08', 'FL21': '1_3_01', 'FL22': '2_2_01', 'FL23': '2_2_08', 'FL24': '1_3_06', 'FL25': '1_2_01',
       'FL26': '1_2_07', 'FL27': '1_2_05',
       'FL28': '1_4_01', 'FL29': '1_4_02', 'FL30': '1_4_03', 'FL31': '1_3_08', 'FL32': '1_4_06', 'FL33': '2_4_09',
       'FL34': '2_5_08',
       'FL35': '1_5_12', 'FL36': '1_5_03', 'FL37': '1_5_01', 'FL38': '1_5_07', 'FL39': '1_5_14',
       'FL40': '2_5_07', 'FL41': '1_5_09'}
d0 = json.load(open('../../data/maps/hutan_pohon.json'))
reg = d0['region']
base = Image.open('atlas_flora_semi_v7.png').convert('RGBA')   # sumber tunggul/kayu/batu
sprites = {}
for code, nm in MAP.items():
    s = Image.open(f'panas/{nm}.png').convert('RGBA')
    h = reg[code][3]; w = max(1, round(s.width * h / s.height))
    sprites[code] = s.resize((w, h), Image.LANCZOS)
KEEP = []   # v8: tanpa tunggul/kayu/batu v7
for code in KEEP:
    x, y, w, h = reg[code]; sprites[code] = base.crop((x, y, x + w, y + h))
W = 1024; x = y = 0; rowh = 0; pos = {}
for code, s_ in sorted(sprites.items(), key=lambda kv: -kv[1].height):
    if x + s_.width + 2 > W: x = 0; y += rowh + 2; rowh = 0
    pos[code] = (x, y); x += s_.width + 2; rowh = max(rowh, s_.height)
at = Image.new('RGBA', (W, y + rowh))
rp = {}
for code, s_ in sprites.items():
    at.paste(s_, pos[code]); rp[code] = [pos[code][0], pos[code][1], s_.width, s_.height]
at.save('../../assets/flora/atlas_flora_v8.png', optimize=True)
for m in ('ladang', 'hutan', 'danau'):
    f = f'../../data/maps/{m}_pohon.json'; d = json.load(open(f))
    d.pop('atlas_panas', None); d.pop('region_panas', None)
    d['atlas'] = 'flora/atlas_flora_v8.png'; d['region'] = rp
    for k_ in ('pohon', 'tebang'): d[k_] = [t for t in d[k_] if t['obj'] in rp]
    json.dump(d, open(f, 'w'), ensure_ascii=False, separators=(',', ':'))
print('atlas v8', at.size, len(rp))
