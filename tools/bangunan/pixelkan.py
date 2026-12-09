"""Turn a building image into true pixel art at the tiles' pixel density (1 tile = 32 px).
usage: python3 pixelkan.py <source.png> <out.png> <width_px> [colors]"""
import sys
import numpy as np
from PIL import Image
src, out, W = sys.argv[1], sys.argv[2], int(sys.argv[3])
n = int(sys.argv[4]) if len(sys.argv) > 4 else 64
im = Image.open(src).convert('RGBA'); im = im.crop(im.getbbox())
H = round(im.height * W / im.width)
a = np.array(im.resize((W, H), Image.BOX if W <= im.width else Image.LANCZOS)); al = a[:, :, 3] > 128
pal = Image.fromarray(a[:, :, :3][al].reshape(-1, 1, 3).astype(np.uint8)).quantize(colors=n, method=Image.FASTOCTREE, kmeans=4)
q = Image.fromarray(a[:, :, :3]).quantize(palette=pal, dither=Image.NONE).convert('RGB')
Image.fromarray(np.dstack([np.array(q), np.where(al, 255, 0).astype(np.uint8)]), 'RGBA').save(out)
print(out, W, H)
