"""Дорожки звука для живой сцены «Остров, где шёл дождь» — из принятого эскиза (`zvuk_dozhd.py`, r1, автор: «оно!»).

Эскиз — одна запись на 48 секунд; игре нужны отдельные дорожки, которые она смешивает сама по ходу сцены:
петли (пустота, дождь снаружи, дождь под стулом, гул Фотона, его тёплая вторая нота) и короткие звуки
(шаг, капля бьёт в Фотона, капля тает у огонька, смех без голоса). Петли сшиты без щелчка: хвост
плавно уходит в начало. Те же рецепты, что в эскизе.

  uv run --with numpy --with scipy python tools/zvuk_stemy.py      → igra/dozhd/zvuk/*.wav
"""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(KOREN, "igra", "dozhd", "zvuk")
rng = np.random.default_rng(11)


def lp(x, f):
    return sosfilt(butter(2, f, "low", fs=SR, output="sos"), x)


def hp(x, f):
    return sosfilt(butter(2, f, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], "band", fs=SR, output="sos"), x)


def pan(x, p):
    a = (np.asarray(p) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=-1)


def petlya(make, sek, shov=2.0):
    """Сделать sek+shov секунд и сшить: последние shov секунд плавно входят в первые."""
    n, m = int(sek * SR), int(shov * SR)
    x = make(n + m)
    a = np.sin(np.linspace(0, np.pi / 2, m))[:, None] if x.ndim == 2 else np.sin(np.linspace(0, np.pi / 2, m))
    b = np.cos(np.linspace(0, np.pi / 2, m))[:, None] if x.ndim == 2 else np.cos(np.linspace(0, np.pi / 2, m))
    y = x[:n].copy()
    y[:m] = x[:m] * a + x[n:n + m] * b
    return y


def zapis(name, x, peak=0.7):
    x = np.asarray(x, dtype=float)
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name}: {len(x) / SR:.1f} с")


def pustota(n):
    t = np.arange(n) / SR
    gul = 0.05 * np.sin(2 * np.pi * 55 * t) + 0.035 * np.sin(2 * np.pi * 82.6 * t + 1.3)
    gul *= 0.7 + 0.3 * np.sin(2 * np.pi * 0.1 * t)
    veter = lp(np.cumsum(rng.standard_normal(n)) * 0.002, 400)
    veter = veter - lp(veter, 3)                     # убрать медленный дрейф
    veter = veter / (np.abs(veter).max() + 1e-9) * 0.05
    return gul + veter


def kapli(n, vnutri=False):
    x = np.zeros((n, 2)) if not vnutri else np.zeros(n)
    sec = 0.0
    while True:
        sec += rng.exponential(1 / 36)
        i = int(sec * SR)
        if i >= n - SR // 5:
            break
        a = rng.uniform(0.02, 0.07)
        if not vnutri:
            L = int(SR * rng.uniform(0.03, 0.09))
            tt = np.arange(L) / SR
            ping = np.sin(2 * np.pi * rng.uniform(2200, 6500) * tt) * np.exp(-tt * rng.uniform(40, 90))
            ping += 0.3 * rng.standard_normal(L) * np.exp(-tt * 300)
            x[i:i + L] += pan(ping * a, rng.uniform(-0.9, 0.9))
        else:
            L = int(SR * 0.06)
            tt = np.arange(L) / SR
            tuk = (np.sin(2 * np.pi * rng.uniform(700, 1500) * tt) * 0.5 + rng.standard_normal(L) * 0.5)
            x[i:i + L] += tuk * np.exp(-tt * 70) * a * 0.8
    return x


def dozhd_snaruzhi(n):
    return kapli(n) + pan(hp(rng.standard_normal(n), 3500) * 0.012, 0.0)


def dozhd_vnutri(n):
    dom = lp(kapli(n, vnutri=True), 1800) + lp(rng.standard_normal(n), 700) * 0.01
    ir_t = np.arange(int(SR * 0.45)) / SR
    ir = rng.standard_normal(len(ir_t)) * np.exp(-ir_t * 9)
    ir = bp(ir, 160, 900) + 0.6 * np.sin(2 * np.pi * 240 * ir_t) * np.exp(-ir_t * 12) \
        + 0.4 * np.sin(2 * np.pi * 410 * ir_t) * np.exp(-ir_t * 14)
    ir /= np.abs(ir).sum() / 40
    return fftconvolve(dom, ir)[:n] * 0.9 + dom * 0.5


def gul(sek):
    """10 с: целое число периодов у всех частот — петля без шва."""
    t = np.arange(int(sek * SR)) / SR
    g = np.sin(2 * np.pi * 110 * t) * 0.06 + np.sin(2 * np.pi * 220 * t + 0.5) * 0.025 \
        + np.sin(2 * np.pi * 330 * t + 1.1) * 0.01
    return g * (0.85 + 0.15 * np.sin(2 * np.pi * 0.2 * t))


def terc(sek):
    t = np.arange(int(sek * SR)) / SR
    return np.sin(2 * np.pi * 138.6 * t) * 0.03 * (0.85 + 0.15 * np.sin(2 * np.pi * 0.1 * t))


def shag():
    L = int(SR * 0.22)
    tt = np.arange(L) / SR
    return lp(rng.standard_normal(L), 260) * np.exp(-tt * 28)


def udar():
    """Капля бьёт в Фотона: холодный «тсс» и короткий звон."""
    L = int(SR * 0.25)
    tt = np.arange(L) / SR
    tss = hp(rng.standard_normal(L), 5000) * np.exp(-tt * 30) * 0.5
    zvon = np.sin(2 * np.pi * 3100 * tt) * np.exp(-tt * 25) * 0.4
    return tss + zvon


def iskra():
    """Капля тает у огонька: тихий тёплый «дзинь» пониже."""
    L = int(SR * 0.3)
    tt = np.arange(L) / SR
    return np.sin(2 * np.pi * 1320 * tt) * np.exp(-tt * 14) * 0.5 + np.sin(2 * np.pi * 1980 * tt) * np.exp(-tt * 20) * 0.2


def smeh():
    """Смех без голоса: три тёплые ноты гула вверх, коротко."""
    out = np.zeros(int(SR * 1.2))
    for k, f in enumerate([220, 277.2, 330]):
        L = int(SR * 0.6)
        tt = np.arange(L) / SR
        nota = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2 * f * tt)) * np.exp(-tt * 5) \
            * np.clip(tt / 0.02, 0, 1)
        i = int(SR * 0.13 * k)
        out[i:i + L] += nota * (0.8 - 0.15 * k)
    return lp(out, 2500)


def golos():
    """Голос без слов: короткий тёплый звук на каждую букву реплики (как имитация речи в играх).
    Высоту меняет игра; основа — та же семья нот, что гул Фотона."""
    L = int(SR * 0.075)
    tt = np.arange(L) / SR
    f = 330.0
    ton = np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(2 * np.pi * 2 * f * tt) + 0.15 * np.sin(2 * np.pi * 3 * f * tt)
    return lp(ton * np.clip(tt / 0.005, 0, 1) * np.exp(-tt * 45), 3000)


def veter():
    """Порыв ветра (3,2 с): нарастает, держится, стихает — его слышно раньше, чем поднимется плед."""
    n = int(SR * 3.2)
    t = np.arange(n) / SR
    ogib = np.interp(t, [0, 1.2, 2.6, 3.2], [0, 1, 0.9, 0])
    shum = rng.standard_normal(n)
    nizk = lp(shum, 500) * 0.9
    svist = bp(shum, 900, 2200) * 0.35 * np.interp(t, [0, 1.2, 2.2, 3.2], [0, 1, 0.6, 0])
    return pan((nizk + svist) * ogib, np.interp(t, [0, 3.2], [0.6, -0.6]))


def hlop():
    """Плед хлопает на ветру: несколько глухих рывков ткани."""
    out = np.zeros(int(SR * 0.8))
    for k in range(4):
        L = int(SR * 0.12)
        tt = np.arange(L) / SR
        i = int(SR * (0.05 + 0.16 * k))
        out[i:i + L] += lp(rng.standard_normal(L), 900) * np.exp(-tt * 30) * (1 - 0.18 * k)
    return out


def tuk():
    """Стук по ножке стула: сухое дерево."""
    L = int(SR * 0.35)
    tt = np.arange(L) / SR
    return (np.sin(2 * np.pi * 190 * tt) * 0.7 + np.sin(2 * np.pi * 410 * tt) * 0.4) * np.exp(-tt * 22) \
        + lp(rng.standard_normal(L), 2000) * np.exp(-tt * 120) * 0.5


def chajnik():
    """Далёкий свист чайника — память о доме: тонкий, за стенкой, с дрожью."""
    n = int(SR * 2.2)
    t = np.arange(n) / SR
    f = 1850 + 120 * np.clip(t / 1.2, 0, 1) + 14 * np.sin(2 * np.pi * 6 * t)
    ton = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.2 * bp(rng.standard_normal(n), 1500, 2600)
    return lp(ton * np.interp(t, [0, 0.4, 1.7, 2.2], [0, 1, 0.8, 0]), 2400)


def shoroh(n):
    """Шорох мокрой шерсти, петля: громкость задаёт игра по скорости рывка."""
    sh = bp(rng.standard_normal(n), 300, 2400)
    t = np.arange(n) / SR
    mod = 0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 3.3 * t + rng.uniform(0, 6))) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.7 * t))
    return lp(sh * mod, 1800) * 0.5


def akkord():
    """Удача: тёплый аккорд из нот гула — мир подтверждает, что получилось."""
    n = int(SR * 2.4)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, f in enumerate([110.0, 138.6, 165.0, 220.0]):
        out += np.sin(2 * np.pi * f * t) * np.clip((t - 0.06 * k) / 0.05, 0, 1) * np.exp(-t * 1.4) * (1 - 0.15 * k)
    return lp(out, 1500)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    zapis("pustota.wav", petlya(pustota, 20), peak=0.5)
    zapis("dozhd_snaruzhi.wav", petlya(dozhd_snaruzhi, 16), peak=0.6)
    zapis("dozhd_vnutri.wav", petlya(dozhd_vnutri, 16), peak=0.6)
    zapis("gul.wav", gul(10), peak=0.6)
    zapis("gul_terc.wav", terc(10), peak=0.5)
    zapis("shag.wav", shag(), peak=0.5)
    zapis("udar.wav", udar(), peak=0.35)
    zapis("iskra.wav", iskra(), peak=0.25)
    zapis("smeh.wav", smeh(), peak=0.5)
    zapis("golos.wav", golos(), peak=0.45)
    zapis("veter.wav", veter(), peak=0.55)
    zapis("hlop.wav", hlop(), peak=0.5)
    zapis("tuk.wav", tuk(), peak=0.5)
    zapis("chajnik.wav", chajnik(), peak=0.2)
    zapis("shoroh.wav", petlya(shoroh, 6), peak=0.4)
    zapis("akkord.wav", akkord(), peak=0.5)
