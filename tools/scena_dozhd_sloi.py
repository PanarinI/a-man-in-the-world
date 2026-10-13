"""Состояния пледа для сцены «Остров, где шёл дождь» — из кадров генератора берётся только сам плед и кладётся на
неизменный фон (igra/dozhd/fon.png), чтобы при смене состояний вокруг ничего не дрожало.

  uv run --with pillow --with numpy --with scipy python tools/scena_dozhd_sloi.py <имя> <кадр.png> x0 y0 x1 y1
  → igra/dozhd/<имя>.png  (маска — где кадр отличается от фона, только внутри прямоугольника)
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

imya, src = sys.argv[1], sys.argv[2]
x0, y0, x1, y1 = map(int, sys.argv[3:7])
fon = np.asarray(Image.open("igra/dozhd/fon.png").convert("RGB")).astype(float)
gen = np.asarray(Image.open(src).convert("RGB").resize((fon.shape[1], fon.shape[0]))).astype(float)
d = np.sqrt(((ndimage.uniform_filter(gen, (5, 5, 1)) - ndimage.uniform_filter(fon, (5, 5, 1))) ** 2).sum(axis=2))
m = d > 34
okno = np.zeros_like(m)
okno[y0:y1, x0:x1] = True
m &= okno
m = ndimage.binary_opening(m, iterations=2)
m = ndimage.binary_closing(m, iterations=6)
m = ndimage.binary_fill_holes(m)
lab, n = ndimage.label(m)
if n:
    razm = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    m = np.isin(lab, 1 + np.nonzero(razm > 1500)[0])     # только крупное: сам плед, без пылинок
m = ndimage.binary_dilation(m, iterations=3)
a = ndimage.gaussian_filter(m.astype(float), 2.5)[..., None]
out = gen * a + fon * (1 - a)
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(f"igra/dozhd/{imya}.png")
print(f"{imya}: маска {int(m.sum())} пикселей")
