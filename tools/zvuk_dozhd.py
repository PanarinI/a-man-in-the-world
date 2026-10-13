"""Звуковой эскиз сцены «Остров, где шёл дождь» (сказка, глава 4) — синтез кодом, без сэмплов.

Порядок сцены (≈48 с): пустота гудит → начинается звёздный дождь, колючий и звонкий; капли бьют в Фотона,
и его тёплый гул дрожит и слабеет → шаги к стулу → под сиденьем дождь глохнет, как по оконному стеклу,
дерево отвечает, гул Фотона теплеет → пауза на реплику («непустая тишина») → затихание.
Без голоса и дыхания (решение 2024 года). Судит ухо автора.

  uv run --with numpy --with scipy python tools/zvuk_dozhd.py      → zvuk/variants/ostrov-dozhd--rN.wav
"""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
DUR = 48.0
N = int(SR * DUR)
KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V = os.path.join(KOREN, "zvuk", "variants")
rng = np.random.default_rng(7)
t = np.arange(N) / SR

T_DOZHD = 3.0        # начало дождя
T_SHAGI = 15.0       # Фотон идёт к стулу
T_POD = 23.0         # он под стулом
T_REPLIKA = 32.0     # пауза на реплику
T_KONEC = 44.0       # затихание


def env(points):
    """Кусочно-линейная огибающая по точкам (время, уровень)."""
    xs, ys = zip(*points)
    return np.interp(t, xs, ys)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def pan(x, p):
    """p от -1 (лево) до 1 (право), равная мощность."""
    a = (np.asarray(p) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


# ── 1. Пустота: низкий холодный гул и ветер
gul = 0.05 * np.sin(2 * np.pi * 55 * t) + 0.035 * np.sin(2 * np.pi * 82.6 * t + 1.3)
gul *= 0.7 + 0.3 * np.sin(2 * np.pi * 0.07 * t)
veter = lp(np.cumsum(rng.standard_normal(N)) * 0.002, 400)
veter = veter / (np.abs(veter).max() + 1e-9) * 0.05
pustota = (gul + veter) * env([(0, 0), (2, 1), (T_POD, 1), (T_POD + 4, 0.35), (T_KONEC, 0.3), (DUR, 0)])
mix = pan(pustota, 0.0)

# ── 2. Звёздный дождь снаружи: колючие звонкие капли + шелест
gustota = env([(0, 0), (T_DOZHD, 0), (T_DOZHD + 6, 1), (DUR, 1)])
snaruzhi = env([(0, 1), (T_POD, 1), (T_POD + 2.5, 0), (DUR, 0)])   # доля «снаружи»
vnutri = 1 - snaruzhi                                               # доля «под стулом»

kapli_out = np.zeros((N, 2))
kapli_in = np.zeros(N)
sec = T_DOZHD
while sec < DUR - 0.2:
    sec += rng.exponential(1 / (6 + 30 * gustota[int(sec * SR)]))
    i = int(sec * SR)
    if i >= N - SR // 5:
        break
    # снаружи: высокий стеклянный «динь»
    L = int(SR * rng.uniform(0.03, 0.09))
    tt = np.arange(L) / SR
    f = rng.uniform(2200, 6500)
    ping = np.sin(2 * np.pi * f * tt) * np.exp(-tt * rng.uniform(40, 90))
    ping += 0.3 * rng.standard_normal(L) * np.exp(-tt * 300)
    a = rng.uniform(0.02, 0.07)
    kapli_out[i:i + L] += pan(ping * a, rng.uniform(-0.9, 0.9))
    # под стулом: та же капля — глухой стук по дереву/стеклу
    L2 = int(SR * 0.06)
    tt2 = np.arange(L2) / SR
    f2 = rng.uniform(700, 1500)
    tuk = (np.sin(2 * np.pi * f2 * tt2) * 0.5 + rng.standard_normal(L2) * 0.5) * np.exp(-tt2 * 70)
    kapli_in[i:i + L2] += tuk * a * 0.8

shelest = hp(rng.standard_normal(N), 3500) * 0.012 * gustota
mix += kapli_out * snaruzhi[:, None] + pan(shelest * snaruzhi, 0.0)

# дождь, услышанный из-под сиденья: глухо, как по оконному стеклу, дерево откликается
dom = lp(kapli_in, 1800) + lp(rng.standard_normal(N), 700) * 0.01 * gustota
ir_t = np.arange(int(SR * 0.45)) / SR
ir = rng.standard_normal(len(ir_t)) * np.exp(-ir_t * 9)
ir = bp(ir, 160, 900) + 0.6 * np.sin(2 * np.pi * 240 * ir_t) * np.exp(-ir_t * 12) \
     + 0.4 * np.sin(2 * np.pi * 410 * ir_t) * np.exp(-ir_t * 14)
ir /= np.abs(ir).sum() / 40
dom = fftconvolve(dom, ir)[:N] * 0.9 + dom * 0.5
mix += pan(dom * vnutri, -0.15)

# ── 3. Гул Фотона: тёплый, дрожит и слабеет от капель, под стулом теплеет и крепнет
kholod = env([(0, 1), (T_DOZHD, 1), (T_DOZHD + 8, 0.45), (T_POD, 0.4), (T_POD + 4, 1.25),
              (T_KONEC, 1.2), (DUR, 0)])
drozh = 1 + 0.25 * np.sin(2 * np.pi * 5.5 * t) * env([(0, 0), (T_DOZHD + 2, 0), (T_DOZHD + 8, 1),
                                                       (T_POD, 1), (T_POD + 3, 0), (DUR, 0)])
foton = (np.sin(2 * np.pi * 110 * t) * 0.06 + np.sin(2 * np.pi * 220 * t + 0.5) * 0.025
         + np.sin(2 * np.pi * 330 * t + 1.1) * 0.01)
terc = np.sin(2 * np.pi * 138.6 * t) * 0.03 * env([(0, 0), (T_POD + 1, 0), (T_POD + 6, 1), (T_KONEC, 1),
                                                   (DUR, 0)])
foton = (foton + terc) * kholod * drozh * (0.85 + 0.15 * np.sin(2 * np.pi * 0.2 * t))
foton = lp(foton, 900)
pos = env([(0, 0.35), (T_SHAGI, 0.35), (T_POD, -0.15), (DUR, -0.15)])   # идёт влево, к стулу
mix += pan(foton, pos)

# ── 4. Шаги к стулу: мягкие глухие
for k in range(7):
    s0 = T_SHAGI + 0.95 + k * 1.05 + rng.uniform(-0.06, 0.06)
    i = int(s0 * SR)
    L = int(SR * 0.16)
    tt = np.arange(L) / SR
    shag = lp(rng.standard_normal(L), 260) * np.exp(-tt * 28) * 0.5
    p = 0.35 - 0.5 * k / 6
    mix[i:i + L] += pan(shag, p)

# ── 5. Пауза на реплику: всё на полтона тише
tishe = env([(0, 1), (T_REPLIKA - 0.5, 1), (T_REPLIKA + 0.8, 0.55), (T_REPLIKA + 5, 0.55),
             (T_REPLIKA + 7, 0.85), (DUR, 0.85)])
mix *= tishe[:, None]

# ── мастер: мягкий лимитер, вход и выход
fade = env([(0, 0), (0.8, 1), (DUR - 3, 1), (DUR, 0)])
mix *= fade[:, None]
mix = np.tanh(mix * 1.6) / 1.6
mix /= np.abs(mix).max() / 0.7

os.makedirs(V, exist_ok=True)
n = 1
while os.path.exists(os.path.join(V, f"ostrov-dozhd--r{n}.wav")):
    n += 1
dst = os.path.join(V, f"ostrov-dozhd--r{n}.wav")
with wave.open(dst, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype("<i2").tobytes())

# контроль: громкость по секундам
rms = [float(np.sqrt((mix[int(s * SR):int((s + 1) * SR)] ** 2).mean())) for s in range(int(DUR))]
print(dst)
print("RMS по 4 с:", " ".join(f"{np.mean(rms[k:k + 4]):.3f}" for k in range(0, len(rms), 4)))
