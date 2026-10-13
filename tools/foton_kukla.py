"""Фотон-кукла для живой сцены: вырезать фигуру из кадра генератора (ровный фон), убрать голову (её рисует игра —
яркость головы = тепло), уменьшить до роста в игре. Печатает точки опоры для dozhd.gd.

  uv run --with pillow --with numpy --with scipy python tools/foton_kukla.py <кадр.png> <рост_px> → igra/dozhd/foton.png
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

src, rost = sys.argv[1], float(sys.argv[2])
a = np.asarray(Image.open(src).convert("RGB")).astype(float)
h, w, _ = a.shape
kraj = np.concatenate([a[:8].reshape(-1, 3), a[-8:].reshape(-1, 3), a[:, :8].reshape(-1, 3), a[:, -8:].reshape(-1, 3)])
bg = np.median(kraj, axis=0)
alpha = np.clip((np.sqrt(((a - bg) ** 2).sum(axis=2)) - 14) / 22, 0, 1)
lab, n = ndimage.label(alpha > 0.5)
glav = 1 + int(np.argmax(ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))))
alpha *= ndimage.binary_dilation(lab == glav, iterations=6)
lum = a.mean(axis=2)
yark = (lum > 200) & (alpha > 0.5)
yark[int(h * 0.4):] = False
ys, xs = np.nonzero(yark)
cy, cx, r = ys.mean(), xs.mean(), np.sqrt(yark.sum() / np.pi)
Y, X = np.mgrid[0:h, 0:w]
alpha[(np.sqrt((X - cx) ** 2 + (Y - cy) ** 2) < r * 1.45) & (Y < cy + r * 0.98)] = 0   # голова и её ореол
ys, xs = np.nonzero(alpha > 0.05)
y0, y1, x0, x1 = max(0, int(cy - r * 1.2)), ys.max() + 2, xs.min() - 2, xs.max() + 3
pm = np.dstack([a, alpha * 255])[y0:y1, x0:x1]
pm[..., :3] *= pm[..., 3:4] / 255                     # предумножить — без тёмной каймы при уменьшении
k = rost / (ys.max() - (cy - r))
im = Image.fromarray(pm.astype(np.uint8), "RGBA")
im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
b = np.asarray(im).astype(float)
al = b[..., 3:4] / 255
b[..., :3] = np.where(al > 0.003, b[..., :3] / np.maximum(al, 0.003), 0)
Image.fromarray(np.clip(b, 0, 255).astype(np.uint8), "RGBA").save("igra/dozhd/foton.png")
nogi_x = (xs[ys > ys.max() - 30].mean() - x0) * k
print(f"спрайт {im.size}; ноги ({nogi_x:.1f}, {(ys.max() - y0) * k:.1f}); "
      f"голова ({(cx - x0) * k:.1f}, {(cy - y0) * k:.1f}); радиус головы {r * k:.1f}")
