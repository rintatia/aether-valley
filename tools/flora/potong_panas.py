"""Potong 2 lembar flora musim panas (sumber_panas/) -> sprite transparan (panas/*.png).
Latar lembar = gradasi buram halus; sprite piksel = tepi tajam. Maka masker = daerah bergradien tinggi
(ditutup & diisi), latar & pendar halus terbuang. Urut per baris lalu kiri->kanan."""
import numpy as np, os, glob
from PIL import Image
from scipy import ndimage as nd

ROWB = {'lembar1': [0, 335, 547, 727, 882, 1024], 'lembar2': [0, 320, 494, 672, 843, 1024]}
os.makedirs('panas', exist_ok=True)
for f in glob.glob('panas/*.png'): os.remove(f)
n_out = 0
for n, rb in ROWB.items():
    im = Image.open(f'sumber_panas/{n}.png').convert('RGB'); a = np.array(im).astype(float)
    g = np.zeros(a.shape[:2])
    for c in range(3):
        g = np.maximum(g, np.abs(nd.sobel(a[..., c], 0)) + np.abs(nd.sobel(a[..., c], 1)))
    edge = g > 90
    m = nd.binary_dilation(edge, iterations=2)
    m = nd.binary_closing(m, iterations=3)
    m = nd.binary_fill_holes(m)
    m = nd.binary_erosion(m, iterations=3)
    m = nd.binary_opening(m, iterations=2)
    for ri in range(len(rb) - 1):
        band = np.zeros_like(m); band[rb[ri]:rb[ri + 1]] = True
        mm = m & band
        lb, k = nd.label(mm)
        objs = []
        for i, sl in enumerate(nd.find_objects(lb)):
            area = (lb[sl] == i + 1).sum()
            if area < 900: continue
            objs.append((sl[1].start, i + 1, sl))
        if n == 'lembar1' and ri == 0:     # 3 pohon tengah bersentuhan: belah di kolom antar-pohon
            out = []
            for x0, idx, sl in objs:
                if sl[1].stop - sl[1].start > 400:
                    for a_, b_ in ((sl[1].start, 560), (560, 790), (790, sl[1].stop)):
                        sub = (lb == idx); sub[:, :a_] = False; sub[:, b_:] = False
                        nl, kk = nd.label(sub)
                        szz = np.bincount(nl.ravel()); szz[0] = 0; big = nl == szz.argmax()
                        lb[big] = lb.max() + 1; s2 = nd.find_objects(big.astype(int))[0]
                        out.append((s2[1].start, int(lb.max()), s2))
                else: out.append((x0, idx, sl))
            objs = out
        objs.sort()
        for ci, (_, idx, sl) in enumerate(objs):
            mk = nd.binary_fill_holes(lb[sl] == idx)
            rgba = np.dstack([np.array(im)[sl], (mk * 255).astype(np.uint8)])
            s = Image.fromarray(rgba); s = s.crop(s.getbbox())
            s.save(f'panas/{n[-1]}_{ri + 1}_{ci + 1:02d}.png'); n_out += 1
print(n_out)
