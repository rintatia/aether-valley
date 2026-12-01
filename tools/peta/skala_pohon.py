"""Skala nyata pohon di peta (hutan/ladang/danau): pohon besar +-6x tinggi karakter.
Tapak batang (penghalang) tetap selebar batang asli. Aman dijalankan ulang (memakai 's0' / 'tapak0')."""
import json, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..') + '/'
FAKTOR = {**{'FL%02d' % i: 2.55 for i in range(1, 13)}, 'FL13': 2.4, 'FL14': 2.0, 'FL17': 2.4}
for m in ['hutan', 'ladang', 'danau']:
    p = ROOT + 'data/maps/%s_pohon.json' % m
    d = json.load(open(p))
    t0 = d.setdefault('tapak0', dict(d['tapak']))
    for code, f in FAKTOR.items():
        if code in t0:
            d['tapak'][code] = round(t0[code] / f, 4)
    d['faktor_skala'] = FAKTOR
    for key in ['pohon', 'tebang']:
        for t in d.get(key, []):
            s0 = t.setdefault('s0', t['skala'])
            t['skala'] = round(s0 * FAKTOR.get(t['obj'], 1.0), 4)
    json.dump(d, open(p, 'w'), separators=(',', ':'))
    print(m, 'ok')
