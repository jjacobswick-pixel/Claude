"""Paints every texture in the game: leaf cards, ground, stone, bark. Run: python3 tools/textures.py"""
import numpy as np, sys
from pathlib import Path
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
from multiprocessing import Pool

OUT = Path(__file__).parent.parent / 'assets/textures'

def fnoise(n, rng, beta=2.0, sx=1.0, sy=1.0, lo=0):
    """Tileable fractal noise in 0..1. sx, sy stretch it; lo removes the largest shapes."""
    fx = np.fft.fftfreq(n)[None, :] * n * sx
    fy = np.fft.fftfreq(n)[:, None] * n * sy
    f = np.hypot(fx, fy); f[0, 0] = 1
    amp = f ** (-beta / 2 - 0.5) * (f > lo)
    v = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * amp).real
    a, b = np.percentile(v, [1, 99])
    return np.clip((v - a) / (b - a), 0, 1)

def mix(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]

def normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    v = np.dstack([-dx, dy, np.ones_like(h)])
    return (v / np.linalg.norm(v, axis=2, keepdims=True) * 0.5 + 0.5) * 255

def save(name, kind, a):
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(OUT / f'{name}_{kind}.png')

class Canvas:
    def __init__(s, w, h, wrap=False):
        s.rgb = np.zeros((h, w, 3)); s.a = np.zeros((h, w)); s.h = np.zeros((h, w)); s.w, s.hh, s.wrap = w, h, wrap

    def leaf(s, x, y, L, W, ang, color, rng, lift=0.0, veins=9, shape=0.42, lobes=0, tatter=0.0):
        """One leaf whose stem sits at x, y and which points along ang."""
        R = int(L + W) + 3
        xs, ys = np.arange(int(x) - R, int(x) + R), np.arange(int(y) - R, int(y) + R)
        if not s.wrap:
            xs, ys = xs[(xs >= 0) & (xs < s.w)], ys[(ys >= 0) & (ys < s.hh)]
        if len(xs) == 0 or len(ys) == 0: return
        X, Y = np.meshgrid(xs - x, ys - y)
        u = (X * np.cos(ang) + Y * np.sin(ang)) / L
        v = (-X * np.sin(ang) + Y * np.cos(ang)) / W
        bend = rng.uniform(-.25, .25); v = v - bend * u * u * L / W * .3
        uu = np.clip(u, 0, 1)
        prof = (uu / shape) ** .7 * (uu < shape) + (1 - (np.maximum(uu - shape, 0) / (1 - shape)) ** 1.7) * (uu >= shape)
        if lobes: prof = prof * (.62 + .38 * np.abs(np.cos(uu * np.pi * lobes)))
        if tatter: prof = prof * (1 - tatter * (np.sin(uu * 90 + np.sign(v) * 2) > .82))
        inside = (u > 0) & (u < 1) & (np.abs(v) < prof)
        if not inside.any(): return
        rib = np.exp(-(v * W / max(1.0, W * .045)) ** 2)
        side = np.abs(np.sin((uu * veins - np.abs(v) * 1.3) * np.pi))
        vein = np.exp(-(side / .16) ** 2) * .55
        shade = .80 + .24 * uu + .16 * np.sign(v) * (1 - np.abs(v)) + rng.uniform(-.10, .10)
        col = np.asarray(color)[None, None] * shade[..., None]
        col = col * (1 - .22 * (np.abs(v) / np.maximum(prof, .01)) ** 3)[..., None]
        col = col + (np.array([48, 52, 20]) * (rib + vein * .5)[..., None])
        hh = lift + (1 - np.abs(v)) * .5 + rib * .35 - vein * .25
        iy, ix = np.nonzero(inside); py, qx = ys[iy] % s.hh, xs[ix] % s.w
        s.rgb[py, qx] = col[iy, ix]; s.a[py, qx] = 1; s.h[py, qx] = hh[iy, ix]

    def stroke(s, pts, r, color):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(2, int(np.hypot(x1 - x0, y1 - y0)))
            for t in np.linspace(0, 1, n):
                cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                X, Y = np.meshgrid(np.arange(int(cx - r), int(cx + r) + 2), np.arange(int(cy - r), int(cy + r) + 2))
                d = np.hypot(X - cx, Y - cy) / r
                m = (d < 1) & (X >= 0) & (Y >= 0) & (X < s.w) & (Y < s.hh)
                s.rgb[Y[m], X[m]] = np.asarray(color) * (1.15 - .5 * d[m])[:, None]; s.a[Y[m], X[m]] = 1; s.h[Y[m], X[m]] = 1 - d[m] ** 2

    def card(s, name):
        """Halve for smooth edges, and bleed colour outward so mipmaps have no dark fringe."""
        half = lambda a: (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4
        a = half(s.a); rgb = half(s.rgb * s.a[..., None])
        fill, w = rgb.copy(), a.copy()
        for sg in (2, 6, 18, 60):
            b = np.dstack([gaussian_filter(rgb[..., i], sg) for i in range(3)]); bw = gaussian_filter(a, sg)
            t = (w < .02) & (bw > 1e-4); fill[t] = b[t]; w[t] = bw[t]
        fill = fill / np.maximum(w, 1e-4)[..., None]
        save(name, 'albedo', np.dstack([fill, a * 255])); save(name, 'normal', normal(gaussian_filter(half(s.h), .8), 3.0))

GREENS = [(58, 92, 30), (72, 108, 36), (44, 78, 30), (88, 116, 42), (52, 88, 40)]
def green(rng, k=1.0): return np.array(GREENS[rng.integers(len(GREENS))]) * rng.uniform(.8, 1.15) * k

def fern():
    rng = np.random.default_rng(1); c = Canvas(1024, 2048)
    c.stroke([(512, 2040), (512, 60)], 9, (88, 84, 40))
    for i in range(46):
        t = i / 45; y = 1960 - 1900 * t; L = 470 * np.sin(np.pi * (.16 + .80 * t)) ** .8 + 25
        for sd in (-1, 1):
            a = -np.pi / 2 + sd * (1.22 - .35 * t); col = green(rng)
            ex, ey = 512 + np.cos(a) * L, y + np.sin(a) * L
            c.stroke([(512, y), (ex, ey)], 2.5, (80, 96, 38))
            for j in range(15):
                q = (j + .5) / 15; l = 50 * (1 - q * .75) * (.5 + .5 * L / 470)
                for s2 in (-1, 1): c.leaf(512 + (ex - 512) * q, y + (ey - y) * q, l, l * .30, a + s2 * 1.05, col, rng, veins=4)
    c.card('fern')

def broadleaf():
    rng = np.random.default_rng(2); c = Canvas(1024, 2048)
    c.stroke([(512, 2040), (512, 1500)], 16, (90, 104, 46))
    c.leaf(512, 1760, 1720, 440, -np.pi / 2, (56, 98, 36), rng, veins=15, shape=.36, tatter=.35); c.card('broadleaf')

def palm():
    rng = np.random.default_rng(3); c = Canvas(1024, 2048)
    c.stroke([(512, 2040), (512, 100)], 11, (120, 116, 56))
    for i in range(54):
        t = i / 53; y = 1900 - 1790 * t; L = 480 * np.sin(np.pi * (.22 + .72 * t)) ** .7 + 40
        for sd in (-1, 1): c.leaf(512, y, L * rng.uniform(.9, 1.05), 17, -np.pi / 2 + sd * (1.05 - .55 * t), green(rng, 1.05), rng, veins=2, shape=.3)
    c.card('palm')

def grass():
    rng = np.random.default_rng(4); c = Canvas(1536, 1536)
    for i in range(120):
        x = 768 + rng.normal(0, 230); L = rng.uniform(500, 1400)
        c.leaf(x, 1530, L, rng.uniform(9, 20), -np.pi / 2 + (x - 768) / 1200 + rng.normal(0, .16), green(rng, rng.uniform(.8, 1.3)), rng, veins=1, shape=.2)
    c.card('grass')

def canopy():
    rng = np.random.default_rng(5); c = Canvas(2048, 2048)
    for b in range(17):
        a = -np.pi / 2 + rng.uniform(-1.5, 1.5); x, y = 1024., 1850.; pts = [(x, y)]
        for k in range(rng.integers(6, 10)):
            a += rng.normal(0, .25); x += np.cos(a) * 122; y += np.sin(a) * 150; pts.append((x, y))
        c.stroke(pts, 7, (74, 60, 42))
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            for t in np.linspace(0, 1, 7):
                for sd in (-1, 1):
                    L = rng.uniform(95, 185)
                    c.leaf(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, L, L * .27, np.arctan2(y1 - y0, x1 - x0) + sd * rng.uniform(.4, 1.3), green(rng, rng.uniform(.65, 1.2)), rng, veins=7)
    c.card('canopy')

def ivy():
    rng = np.random.default_rng(6); c = Canvas(1024, 2048)
    for b in range(12):
        x = rng.uniform(150, 870); end = rng.uniform(900, 2000); pts = [(x + 45 * np.sin(q * 5 + b), q * end) for q in np.linspace(0, 1, 14)]
        c.stroke(pts, 5, (84, 70, 46))
        for px, py in pts:
            for _ in range(5): c.leaf(px + rng.normal(0, 30), py + rng.uniform(0, 100), rng.uniform(65, 125), rng.uniform(32, 55), np.pi / 2 + rng.normal(0, .8), green(rng, rng.uniform(.7, 1.15)), rng, veins=5, lobes=2)
    c.card('ivy')

def litter():
    n = 2048; rng = np.random.default_rng(7); c = Canvas(n, n, True)
    a, b = fnoise(n, rng, 1.6), fnoise(n, rng, .9)
    c.rgb[:] = mix((38, 29, 20), (74, 57, 38), a * .6 + b * .4); c.h[:] = b * .5
    dead = [(112, 78, 44), (90, 60, 34), (134, 98, 56), (76, 54, 36), (100, 88, 52), (66, 48, 34), (120, 70, 38)]
    for i in range(5200):
        L = rng.uniform(26, 92); col = np.array(dead[rng.integers(len(dead))]) * rng.uniform(.55, 1.05)
        if rng.random() < .10: col = green(rng, .8)
        c.leaf(rng.uniform(0, n), rng.uniform(0, n), L, L * rng.uniform(.17, .32), rng.uniform(0, 6.3), col, rng, lift=i / 5200 * .8, veins=6)
    for i in range(130):
        x, y, A, L = rng.uniform(60, n - 60), rng.uniform(60, n - 60), rng.uniform(0, 6.3), rng.uniform(40, 200)
        c.stroke([(x, y), (x + np.cos(A) * L * .5, y + np.sin(A) * L * .5), (x + np.cos(A + .3) * L, y + np.sin(A + .3) * L)], rng.uniform(2.5, 6), (86, 66, 48))
    lit = c.rgb * (.72 + .28 * gaussian_filter(c.h, 5, mode='wrap') / max(1e-3, c.h.max()))[..., None]
    save('litter', 'albedo', lit); save('litter', 'normal', normal(gaussian_filter(c.h, 1, mode='wrap'), 3.4))

def soil():
    n = 1024; rng = np.random.default_rng(8)
    a, b, m = fnoise(n, rng, 2), fnoise(n, rng, .7), fnoise(n, rng, 2.2)
    col = mix(mix((58, 43, 30), (98, 76, 52), a * .5 + b * .5), (52, 70, 28), np.clip((m - .55) * 4, 0, 1) * (.5 + .5 * b))
    save('soil', 'albedo', col * (.8 + .3 * b)[..., None]); save('soil', 'normal', normal(a * 1.5 + b * .5, 5))

def stone():
    n = 2048; rng = np.random.default_rng(9)
    big, mid, fine = fnoise(n, rng, 2.2), fnoise(n, rng, 1.4, lo=6), fnoise(n, rng, .4)
    crack = np.exp(-(np.abs(fnoise(n, rng, 2.0) - .5) / .006) ** 2) * (fnoise(n, rng, 2) > .5)
    pit = np.clip((fnoise(n, rng, .9, lo=30) - .74) * 6, 0, 1)
    lich = np.clip((fnoise(n, rng, 1.5, lo=4) - .70) * 7, 0, 1)
    col = mix((116, 110, 94), (168, 158, 134), big * .55 + mid * .45); col = mix(col, (182, 184, 160), lich * .55)
    drip = fnoise(n, rng, 1.8, sx=.12, sy=1); col = mix(col, (70, 70, 58), np.clip((drip - .55) * 2, 0, .55))
    col = col * (.86 + .22 * fine)[..., None] * (1 - .7 * crack - .35 * pit)[..., None]
    save('stone', 'albedo', col); save('stone', 'normal', normal(gaussian_filter(big * 2 + mid * 2.2 + fine * .25 - crack * .8 - pit * .9, .8, mode='wrap'), 7))

def bark():
    n = 1024; rng = np.random.default_rng(10)
    r = 1 - np.abs(fnoise(n, rng, 1.6, sx=.16, sy=1, lo=1.5) * 2 - 1); f = fnoise(n, rng, .8); m = fnoise(n, rng, 2)
    col = mix((44, 36, 28), (124, 106, 84), np.clip(r * .85 + f * .25, 0, 1)); col = mix(col, (70, 86, 40), np.clip((m - .5) * 2.4, 0, .75))
    save('bark', 'albedo', col); save('bark', 'normal', normal(gaussian_filter(r * 3 + f * .5, .8, mode='wrap'), 6))

def moss():
    n = 1024; rng = np.random.default_rng(11); c = Canvas(n, n, True); a = fnoise(n, rng, 1.6)
    c.rgb[:] = mix((30, 42, 14), (56, 70, 24), a)
    for i in range(7000):
        L = rng.uniform(9, 24); c.leaf(rng.uniform(0, n), rng.uniform(0, n), L, L * .28, rng.uniform(0, 6.3), np.array((78, 100, 30)) * rng.uniform(.6, 1.25), rng, lift=rng.uniform(0, .5), veins=1)
    save('moss', 'albedo', c.rgb); save('moss', 'normal', normal(gaussian_filter(c.h + a * 2, .8, mode='wrap'), 3))

def metal():
    n = 1024; rng = np.random.default_rng(12); v = 150 + 26 * fnoise(n, rng, .3) + 20 * fnoise(n, rng, 1.5) - 14 * fnoise(n, rng, 1, sx=.03, sy=1)
    for _ in range(170):
        x, y, A, L = *rng.uniform(0, n, 2), rng.uniform(-.5, .5), rng.uniform(20, 200); t = np.arange(int(L))
        v[(y + np.sin(A) * t).astype(int) % n, (x + np.cos(A) * t).astype(int) % n] += rng.uniform(15, 60)
    save('metal', 'albedo', np.dstack([v] * 3)); save('metal', 'normal', normal(v / 255, 2))

ALL = [litter, canopy, fern, stone, moss, broadleaf, palm, grass, ivy, soil, bark, metal]
if __name__ == '__main__':
    with Pool(4) as p:
        for r in [p.apply_async(f) for f in ALL]: r.get()
