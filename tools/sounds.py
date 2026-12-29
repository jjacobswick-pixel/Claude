"""Synthesises every sound. Run: python3 tools/sounds.py"""
import numpy as np, wave
from pathlib import Path
from scipy.signal import butter, sosfilt, fftconvolve
R = 44100; rng = np.random.default_rng(5); OUT = Path(__file__).parent.parent / 'assets/sounds'
T = lambda s: np.arange(int(R * s)) / R
hiss = lambda s: rng.standard_normal(int(R * s))
def band(x, lo, hi): return sosfilt(butter(2, [lo, hi], 'band', fs=R, output='sos'), x)
def put(a, b, t, g=1.0): i = int(t * R); n = min(len(b), len(a) - i); a[i:i + n] += b[:n] * g; return a
def room(x, s, g): ir = hiss(s) * np.exp(-T(s) * 5 / s); ir = band(ir, 150, 3500); return x + g * fftconvolve(x, ir)[:len(x)] / np.sqrt((ir ** 2).sum())
def save(n, x, peak=.85):
    x = x / np.abs(x).max() * peak
    with wave.open(str(OUT / f'{n}.wav'), 'wb') as w: w.setparams((1, 2, R, 0, 'NONE', '')); w.writeframes((x * 32767).astype('<i2').tobytes())
t = T(1.1)
save('shot', np.tanh(2.2 * room(band(hiss(1.1), 300, 9000) * np.exp(-t * 55) * 1.6 + np.sin(2 * np.pi * (52 * t + 9 * (1 - np.exp(-t * 32)))) * np.exp(-t * 17) * 1.5 + band(hiss(1.1), 60, 700) * np.exp(-t * 13), .9, .30)))
t = T(.5); save('shot_quiet', room(band(hiss(.5), 400, 2600) * np.exp(-t * 48) + np.sin(2 * np.pi * (70 * t + 4 * (1 - np.exp(-t * 40)))) * np.exp(-t * 28) * .8, .3, .1), .5)
def click(f, s=.09, d=60): q = T(s); return (np.sin(2 * np.pi * f * q) + np.sin(2 * np.pi * f * 2.76 * q) * .6 + band(hiss(s), 1500, 9000) * .9) * np.exp(-q * d)
x = np.zeros(int(R * 1.5)); [put(x, click(f), s, g) for f, s, g in ((900, .12, .7), (520, .22, .5), (640, .78, 1), (1100, .84, .8), (780, 1.18, .8), (1250, 1.27, 1))]; save('reload', x, .6)
save('dry', click(1400), .4); x = np.zeros(int(R * .5)); [put(x, click(f, .15, 35), s) for f, s in ((620, 0), (980, .09), (1500, .16))]; save('attach', x, .55)
t = T(.3); save('hit', band(hiss(.3), 200, 1800) * np.exp(-t * 32) + np.sin(2 * np.pi * 95 * t) * np.exp(-t * 26), .7)
save('step', band(hiss(.3), 180, 1500) * np.exp(-t * 22) * (1 + .8 * np.sin(2 * np.pi * 33 * t)) + band(hiss(.3), 2500, 7000) * np.exp(-t * 34) * .3, .35)
def roar(s, f0):
    t = T(s); env = np.minimum(t * 9, 1) * np.exp(-np.maximum(t - s * .45, 0) * 6 / s); f = f0 * (1 + .35 * np.sin(np.pi * t / s)) * (1 + .03 * np.sin(2 * np.pi * 27 * t)); p = np.cumsum(f) / R
    v = 2 * (p % 1) - 1 + .7 * (2 * ((p * .503) % 1) - 1); v = v * (1 + .5 * band(hiss(s), 20, 70) * 6); return np.tanh((band(v, 250, 900) * 1.6 + band(v, 900, 2400) * .8 + v * .25 + band(hiss(s), 500, 3000) * .35) * 1.6) * env
save('roar', room(roar(1.4, 78), .8, .3)); save('grunt', roar(.38, 105), .7); save('death', room(roar(1.7, 92) * np.linspace(1, .6, len(T(1.7))), .8, .3))
t = T(.45); save('swing', band(hiss(.45), 250, 1700) * np.exp(-((t - .2) / .085) ** 2), .55); t = T(.7); save('slam', np.sin(2 * np.pi * (45 * t + 5 * (1 - np.exp(-t * 20)))) * np.exp(-t * 9) + band(hiss(.7), 80, 1400) * np.exp(-t * 13) * .8)
t = T(1.2); save('pickup', sum(np.sin(2 * np.pi * f * t) * np.exp(-t * 4) * (t > d) for f, d in ((392, 0), (587, .07), (880, .14), (1318, .21))), .4)
t = T(.8); save('orb', np.sin(2 * np.pi * (500 * t - 260 * t * t + np.sin(2 * np.pi * 31 * t) * .9)) * np.exp(-t * 4), .4)
def loop(x, f=.5): n = int(R * f); r = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = y[:n] * r + x[-n:] * (1 - r); return y
S = 16.5; t = T(S); a = band(hiss(S), 200, 1400) * .10 * (1 + .4 * np.sin(2 * np.pi * t / 8))
for f, m, g in ((4300, 38, .05), (5200, 51, .035), (3600, 22, .03)): a += np.sin(2 * np.pi * f * t) * np.clip(np.sin(2 * np.pi * m * t), 0, 1) ** 2 * g * (1 + .7 * np.sin(2 * np.pi * t * .19 + f))
for _ in range(26):
    L = rng.uniform(.08, .3); q = T(L); f = rng.uniform(1500, 3600); c = np.sin(2 * np.pi * (f * q + rng.uniform(-3000, 3000) * q * q + 6 * np.sin(2 * np.pi * rng.uniform(8, 26) * q))) * np.sin(np.pi * q / L) ** 2; at = rng.uniform(0, S - 1.5); g = rng.uniform(.03, .13)
    for k in range(rng.integers(1, 5)): put(a, c, at + k * L * 1.25, g)
save('jungle', loop(a), .5)
S = 8.5; t = T(S); save('hum', loop(sum(np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * r * t)) * g for f, r, g in ((55, .25, 1), (82.5, .125, .6), (110.4, .375, .4), (331, .5, .12), (497, .25, .08)))), .4)
