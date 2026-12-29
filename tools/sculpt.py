"""Sculpts the characters, statue, rocks and ruin blocks as smooth blended shapes, then meshes them.
Paint is stored as vertex colour. Run: python3 tools/sculpt.py"""
import numpy as np, trimesh
from pathlib import Path
from multiprocessing import Pool
from skimage.measure import marching_cubes
from scipy.ndimage import map_coordinates

OUT = Path(__file__).parent.parent / 'assets/models'
V = lambda *a: np.array(a, float)

# ---- Shapes: each returns a distance for points P of shape (..., 3) ----
def ball(P, c, r, rot=0.0):
    """Ellipsoid at c with radii r, rolled about z by rot."""
    q = P - V(*c); r = V(*(r if np.ndim(r) else (r, r, r)))
    if rot:
        cs, sn = np.cos(rot), np.sin(rot); q = np.stack([q[..., 0] * cs + q[..., 1] * sn, -q[..., 0] * sn + q[..., 1] * cs, q[..., 2]], -1)
    k = np.linalg.norm(q / r, axis=-1); return k * (k - 1) / np.maximum(np.linalg.norm(q / r ** 2, axis=-1), 1e-6)
def limb(P, a, b, ra, rb):
    a, b = V(*a), V(*b); d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
def block(P, c, h, r=0.01):
    q = np.abs(P - V(*c)) - V(*h) + r
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
def torus(P, c, R, r, axis=1, squash=1.0):
    q = P - V(*c); o = [i for i in range(3) if i != axis]
    return np.hypot(np.hypot(q[..., o[0]], q[..., o[1]] / squash) - R, q[..., axis]) - r
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def cut(a, b, k=.01): return -smin(-a, b, k)

class Sculpt:
    """Layers of colour. Shapes in one layer melt together; layers sit on top of each other."""
    def __init__(s, lo, hi, voxel):
        ax = [np.arange(l, h, voxel) for l, h in zip(lo, hi)]
        s.P = np.stack(np.meshgrid(*ax, indexing='ij'), -1); s.lo, s.vx, s.layers = V(*lo), voxel, []
        s.X, s.Y, s.Z = s.P[..., 0], s.P[..., 1], s.P[..., 2]
    def add(s, color, shapes, k=.03, carve=(), ck=.012):
        d = shapes[0]
        for e in shapes[1:]: d = smin(d, e, k)
        for c in carve: d = cut(d, c, ck)
        s.layers.append((np.array(color) / 255., d)); return s
    def both(s, f): return [f(-1), f(1)]
    def mesh(s, faces=None):
        D = np.stack([d for _, d in s.layers]); d = D.min(0)
        v, f, _, _ = marching_cubes(d, 0, spacing=(s.vx,) * 3, gradient_direction='descent')
        g = np.stack(np.gradient(d), 0); ijk = (v / s.vx).T
        n = np.stack([map_coordinates(c, ijk, order=1, mode='nearest') for c in g], -1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        per = np.stack([map_coordinates(l, ijk, order=1, mode='nearest') for l in D]); w = np.exp(-per / (s.vx * .22)); w /= w.sum(0)
        col = w.T @ np.stack([c for c, _ in s.layers])
        m = trimesh.Trimesh(v + s.lo, f, vertex_normals=n, process=False)
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.c_[col * 255, np.full(len(col), 255)].astype(np.uint8)); return m

def rig(name, parts):
    """parts: node -> (parent, pivot, mesh). Each limb turns about its own pivot."""
    sc = trimesh.Scene()
    for node, (parent, pivot, m) in parts.items():
        T = np.eye(4); T[:3, 3] = pivot
        sc.add_geometry(m, node_name=node, geom_name=node, parent_node_name=parent, transform=T)
    (OUT / f'{name}.glb').write_bytes(sc.export(file_type='glb', include_normals=True))
    print(name, sum(len(p[2].faces) for p in parts.values()), 'faces')

# ---- The strongman body, shared by the hero and the brutes. Faces +z. ----
def body(name, skin, dark, trunk, boot, strap, metal, gem, head, brute=False, vx=.0125):
    W = 1.16 if brute else 1.0
    def torso():
        s = Sculpt((-.46, -.06, -.30), (.46, .66, .30), vx); P, X, Y, Z = s.P, s.X, s.Y, s.Z
        sh = [ball(P, (0, .10, 0), (.165, .16, .115)), ball(P, (0, .28, 0), (.20 * W, .20, .125)), ball(P, (0, .43, -.01), (.255 * W, .15, .135)), limb(P, (0, .50, -.02), (0, .64, .01), .085, .075)]
        sh += s.both(lambda q: ball(P, (q * .115 * W, .425, .085), (.128 * W, .088, .072), q * .12))
        sh += s.both(lambda q: ball(P, (q * .19 * W, .30, -.05), (.085, .19, .09), -q * .2))
        sh += s.both(lambda q: limb(P, (q * .04, .58, -.03), (q * .24 * W, .50, -.03), .07, .075))
        grooves = [limb(P, (0, .36, .19), (0, .50, .185), .016, .014), limb(P, (0, .06, .155), (0, .33, .17), .012, .010)]
        s.add(skin, sh, .035, grooves, .02)
        for r, y in enumerate((.095, .165, .235, .30)):
            for q in (-1, 1): sh.append(ball(P, (q * .047, y, .108), (.044, .032, .032)))
        for y in (.13, .19, .25): sh += s.both(lambda q: ball(P, (q * .13 * W, y, .075), (.035, .022, .035), q * .6))
        s.layers.pop(); s.add(skin, sh, .014, grooves, .014)
        surf = s.layers[0][1]
        band = np.abs((X * .62 + (Y - .30) * .78)) - .027 if not brute else np.abs(np.abs(X) * .75 - (Y - .22) * .66) - .024
        s.add(strap, [np.maximum(np.maximum(surf - .013, band), np.maximum(Y - .52, .03 - Y))])
        s.add(metal, [np.maximum(np.linalg.norm(P - V(0, .30, .155), axis=-1) - .058, surf - .035)]) if not brute else None
        s.add(gem, [ball(P, (0, .30 if not brute else .27, .19 if not brute else .185), (.034, .034, .026) if not brute else (.055, .07, .035))])
        return s.mesh()
    def hips():
        s = Sculpt((-.30, -.36, -.26), (.30, .16, .26), vx); P, X, Y, Z = s.P, s.X, s.Y, s.Z
        fur = .010 * np.sin(X * 95) * np.sin(Y * 60 + np.sin(X * 40)) + .006 * np.sin(Z * 110)
        core = smin(ball(P, (0, 0, 0), (.185, .13, .135)), smin(ball(P, (-.095, -.09, 0), (.115, .13, .125)), ball(P, (.095, -.09, 0), (.115, .13, .125)), .03), .03)
        s.add(trunk, [core - .012 + fur])
        ang = np.arctan2(X, Z); flap = np.abs(Z - np.sign(Z) * .135) - .016 + fur * .5
        s.add(trunk, [np.maximum(np.maximum(flap, np.abs(X) - .085 + .10 * np.clip(-Y - .1, 0, 1)), np.maximum(Y - .02, -.33 - Y))])
        s.add(strap, [np.maximum(ball(P, (0, .06, 0), (.205, .20, .155)), np.abs(Y - .055) - .036)])
        s.add(metal, [np.maximum(np.hypot(X, Y - .055) - .066, np.abs(Z - .150) - .022)]).add(gem, [ball(P, (0, .055, .172), (.036, .036, .02))])
        return s.mesh()
    def upper(q):
        s = Sculpt((-.19, -.42, -.18), (.19, .20, .18), vx); P = s.P
        s.add(skin, [ball(P, (0, -.01, 0), (.118, .125, .115)), limb(P, (0, -.05, 0), (0, -.33, 0), .078, .062), ball(P, (0, -.18, .040), (.066, .10, .056)), ball(P, (0, -.17, -.045), (.064, .115, .054))], .016)
        if brute or q > 0:
            s.add(metal, [np.maximum(ball(P, (q * .02, .02, 0), (.155, .15, .15)), -.012 - s.Y - q * s.X * .15)])
            s.add(strap, [np.maximum(np.abs(ball(P, (q * .02, .02, 0), (.158, .153, .153))) - .012, np.abs(s.Y + .005 + q * s.X * .15) - .016)])
            for x, z in ((.10, 0), (.03, .10), (.03, -.10)) if brute else ((.06, 0),): s.add((240, 228, 200), [limb(P, (q * x, .10, z), (q * x * 1.5, .19, z * 1.4), .032, .004)])
        return s.mesh()
    def fore(q):
        s = Sculpt((-.13, -.46, -.15), (.13, .09, .17), vx * .9); P, Y = s.P, s.Y
        s.add(skin, [ball(P, (0, 0, 0), .064), ball(P, (q * .012, -.10, 0), (.074, .115, .070)), limb(P, (0, -.05, 0), (0, -.29, 0), .062, .044)], .02)
        fist = [ball(P, (0, -.355, .005), (.050, .056, .056))] + [ball(P, (q * -.010 + .0, -.335 - i * .024, .052), (.036, .0145, .024)) for i in range(4)] + [limb(P, (-q * .05, -.33, .02), (-q * .03, -.365, .06), .019, .016)]
        s.add(skin, fist, .010)
        g = metal if not brute else strap
        s.add(g, [np.maximum(limb(P, (0, -.12, 0), (0, -.29, 0), .083, .062), np.maximum(Y + .145, -.285 - Y))])
        for y in (-.155, -.215, -.275): s.add(strap if not brute else metal, [torus(P, (0, y, 0), .076 + (y + .15) * .16, .0115)])
        if not brute and q < 0: s.add(gem, [ball(P, (q * .06, -.215, .03), (.03, .038, .03))])
        return s.mesh()
    def thigh(q):
        s = Sculpt((-.18, -.52, -.18), (.18, .12, .18), vx); P = s.P
        s.add(skin, [limb(P, (0, 0, 0), (0, -.44, 0), .112, .072), ball(P, (q * .042, -.17, .045), (.075, .18, .068)), ball(P, (-q * .045, -.24, .045), (.055, .13, .055)), ball(P, (0, -.19, -.055), (.078, .17, .062)), ball(P, (0, -.45, .025), (.062, .06, .058))], .018); return s.mesh()
    def shin(q):
        s = Sculpt((-.16, -.56, -.17), (.16, .10, .27), vx); P, X, Y, Z = s.P, s.X, s.Y, s.Z
        s.add(skin, [limb(P, (0, 0, 0), (0, -.2, 0), .068, .07), ball(P, (0, -.13, -.032), (.075, .12, .068))], .02)
        s.add(boot, [limb(P, (0, -.16, -.01), (0, -.45, 0), .092, .068), np.maximum(ball(P, (0, -.49, .07), (.080, .085, .165)), -.545 - Y), ball(P, (0, -.47, -.02), (.072, .075, .08))], .03)
        fur = .012 * np.sin(np.arctan2(X, Z) * 11 + Y * 50)
        s.add(trunk, [torus(P, (0, -.155, -.005), .078, .036) + fur]); s.add(strap, [np.maximum(limb(P, (0, -.3, 0), (0, -.45, 0), .092, .080), np.abs(np.abs(Y + .37) - .05) - .014)])
        return s.mesh()
    parts = {'hips': ('world', (0, 1.0, 0), hips()), 'torso': ('hips', (0, .07, 0), torso()), 'head': ('torso', (0, .60, .015), head())}
    for n, q in (('l', 1), ('r', -1)):
        parts[f'arm_{n}'] = ('torso', (q * .315 * W, .46, -.02), upper(q)); parts[f'fore_{n}'] = (f'arm_{n}', (0, -.33, 0), fore(q))
        parts[f'thigh_{n}'] = ('hips', (q * .115, -.07, 0), thigh(q)); parts[f'shin_{n}'] = (f'thigh_{n}', (0, -.45, 0), shin(q))
    rig(name, parts)

INK, WHITE = (18, 8, 26), (250, 246, 232)

def hero_head():
    sk, lip, hair = (222, 142, 88), (170, 84, 62), (196, 40, 24)
    s = Sculpt((-.24, -.24, -.24), (.24, .36, .22), .0085); P, X, Y, Z = s.P, s.X, s.Y, s.Z
    face = [ball(P, (0, .17, -.01), (.092, .115, .108)), ball(P, (0, .085, .025), (.078, .075, .082)), block(P, (0, .045, .062), (.040, .024, .030), .018), limb(P, (0, -.05, 0), (0, .06, -.01), .076, .066)]
    face += [limb(P, (-.052, .183, .083), (.052, .183, .083), .017, .017), limb(P, (0, .178, .098), (0, .125, .125), .012, .019)] + s.both(lambda q: ball(P, (q * .048, .125, .070), (.030, .020, .030))) + s.both(lambda q: ball(P, (q * .094, .14, -.01), (.016, .032, .022)))
    s.add(sk, face, .014, s.both(lambda q: ball(P, (q * .036, .155, .115), (.022, .013, .020))), .008)
    for q in (-1, 1):
        s.add(WHITE, [ball(P, (q * .036, .155, .085), (.021, .0125, .016))]); s.add((40, 150, 190), [ball(P, (q * .034, .155, .0985), (.0085, .0095, .006))]); s.add(INK, [ball(P, (q * .034, .155, .103), (.0045, .005, .004))])
        s.add((120, 20, 16), [limb(P, (q * .016, .181, .104), (q * .060, .192, .088), .0085, .006)])
    s.add(lip, [limb(P, (-.024, .080, .102), (.024, .080, .102), .0065, .0065)])
    locks = [np.maximum(ball(P, (0, .19, -.035), (.118, .125, .128)), -(ball(P, (0, .11, .10), (.082, .115, .095))))]
    for i in range(17):
        a = np.pi * (.12 + .76 * i / 16) + np.pi; x, z = np.cos(a) * .10, np.sin(a) * .115 - .01
        w = .018 * np.sin(i * 2.3); locks.append(limb(P, (x, .20, z), (x * 1.30 + w, -.02 + .02 * np.sin(i * 3.1), z * 1.15), .034, .030)); locks.append(limb(P, (x * 1.30 + w, -.02 + .02 * np.sin(i * 3.1), z * 1.15), (x * 1.15 - w, -.17 + .035 * np.sin(i * 1.7), z * 1.25 - .01), .030, .007))
    for i in range(7): locks.append(limb(P, (-.07 + i * .023, .235, .065), (-.085 + i * .028, .285 + .012 * (i % 2), -.05), .021, .03))
    s.add(hair, locks, .010)
    s.add((255, 194, 61), [np.maximum(np.abs(ball(P, (0, .17, -.012), (.112, .13, .123))) - .008, np.abs(Y - .222) - .013)]); s.add((24, 200, 180), [ball(P, (0, .224, .108), (.018, .021, .012))])
    return s.mesh()

def brute_head():
    bone, sk = (244, 232, 202), (126, 74, 186)
    s = Sculpt((-.30, -.12, -.22), (.30, .40, .25), .0095); P, X, Y, Z = s.P, s.X, s.Y, s.Z
    s.add(sk, [limb(P, (0, -.08, -.01), (0, .08, -.02), .098, .09), ball(P, (0, .14, -.02), (.110, .12, .12)), ball(P, (0, .035, .055), (.078, .050, .068))], .03)
    s.add((92, 24, 60), [ball(P, (0, .055, .098), (.056, .030, .030))])
    skull = [ball(P, (0, .20, .0), (.132, .125, .138)), ball(P, (0, .125, .075), (.085, .062, .068))] + s.both(lambda q: ball(P, (q * .070, .135, .070), (.040, .030, .042))) + [limb(P, (-.078, .212, .100), (0, .190, .128), .025, .02), limb(P, (.078, .212, .100), (0, .190, .128), .025, .02)]
    s.add(bone, skull, .02, s.both(lambda q: ball(P, (q * .052, .163, .135), (.036, .029, .055), q * .35)) + [limb(P, (0, .142, .16), (0, .112, .155), .008, .017), ball(P, (0, .02, .05), (.10, .062, .12)), limb(P, (.03, .30, .10), (.05, .24, .13), .004, .004), limb(P, (.05, .24, .13), (.03, .215, .14), .004, .004)], .006)
    for q in (-1, 1):
        s.add((255, 60, 150), [ball(P, (q * .050, .162, .100), (.027, .022, .02))]); s.add((255, 235, 250), [ball(P, (q * .046, .162, .117), (.009, .010, .007))])
        s.add((214, 196, 150), [limb(P, (q * .10, .22, .0), (q * .20, .25, .02), .046, .036), limb(P, (q * .20, .25, .02), (q * .245, .33, .06), .036, .021), limb(P, (q * .245, .33, .06), (q * .222, .385, .10), .021, .004)], .012)
        s.add(WHITE, [limb(P, (q * .042, .035, .118), (q * .050, .092, .142), .014, .003)])
    for x in np.linspace(-.045, .045, 6): s.add(bone, [limb(P, (x, .092, .137 - x * x * 6), (x, .068, .140 - x * x * 6), .0095, .006)])
    return s.mesh()

def club():
    s = Sculpt((-.20, -.25, -.20), (.20, .98, .20), .013); P, Y = s.P, s.Y; a = np.arctan2(s.X, s.Z)
    s.add((108, 66, 42), [limb(P, (0, -.2, 0), (0, .82, 0), .030, .092) + .006 * np.sin(a * 5 + Y * 14)]); s.add((232, 190, 90), [torus(P, (0, y, 0), .064 + y * .035, .018) for y in (.36, .84)] + [ball(P, (0, -.21, 0), .045)])
    s.add((255, 80, 170), [ball(P, (0, .58, .072), (.045, .062, .035)), ball(P, (0, .58, -.072), (.045, .062, .035))])
    for i in range(9): t = i * 2.4; y = .48 + (i % 3) * .14; s.add((244, 232, 202), [limb(P, (np.cos(t) * .07, y, np.sin(t) * .07), (np.cos(t) * .175, y + .03, np.sin(t) * .175), .028, .004)])
    rig('club', {'club': ('world', (0, 0, 0), s.mesh())})

# ---- Realistic scenery: grey sculpts that take the stone texture ----
def rough(P, amp, f, seed):
    r = np.random.default_rng(seed); d = 0
    for i in range(12):
        k = r.normal(size=3); k *= f * (1 + i * .45) / np.linalg.norm(k); d = d + np.sin(P @ k + r.uniform(0, 6)) / (1 + i * .5)
    return d * amp / 3

def statue():
    """A colossal weathered head: long skull, almond eyes, a band of glyphs."""
    s = Sculpt((-1.5, -.1, -1.4), (1.5, 4.6, 1.5), .045); P, X, Y, Z = s.P, s.X, s.Y, s.Z; g = (128, 128, 128)
    f = [ball(P, (0, 3.0, -.10), (1.12, 1.45, 1.10)), ball(P, (0, 1.75, .10), (.80, 1.0, .82)), ball(P, (0, .95, .42), (.42, .42, .45)), limb(P, (0, 0, -.1), (0, 1.2, -.1), .72, .52)]
    f += [limb(P, (0, 2.45, .93), (0, 1.62, 1.07), .10, .17), limb(P, (-.72, 2.72, .74), (0, 2.42, 1.0), .15, .13), limb(P, (.72, 2.72, .74), (0, 2.42, 1.0), .15, .13), limb(P, (-.26, 1.20, .86), (.26, 1.20, .86), .10, .10)] + s.both(lambda q: ball(P, (q * .52, 1.75, .56), (.26, .30, .26)))
    c = s.both(lambda q: ball(P, (q * .47, 2.18, .98), (.43, .23, .34), q * .42)) + [limb(P, (-.34, 1.20, .99), (.34, 1.20, .99), .028, .028)]
    c += [np.maximum(np.abs(np.abs(Y - 3.45) - .30) - .035, -(ball(P, (0, 3.0, -.10), (1.06, 1.39, 1.04))))]
    for i in range(9): a = (i - 4) * .36; c.append(torus(P, (np.sin(a) * 1.08, 3.45, np.cos(a) * 1.03 - .1), .13, .03, 2))
    s.add(g, f, .16, c, .04); e = s.both(lambda q: ball(P, (q * .47, 2.18, .74), (.37, .18, .20), q * .42)); s.add(g, e)
    n = rough(P, .045, 3, 3) + rough(P, .02, 11, 4); chunk = ball(P, (1.05, 3.9, .3), (.55, .6, .6)) + rough(P, .12, 5, 9)
    s.layers = [(l, cut(d + n, chunk, .05)) for l, d in s.layers]; rig('statue', {'statue': ('world', (0, 0, 0), s.mesh())})

def rocks():
    for i in range(3):
        s = Sculpt((-1.5, -1.1, -1.5), (1.5, 1.3, 1.5), .062); r = np.random.default_rng(20 + i); P = s.P
        d = ball(P, (0, 0, 0), (1.05, .75, .95))
        for _ in range(12):
            n = r.normal(size=3); n /= np.linalg.norm(n); d = cut(d, -(P @ n - r.uniform(.45, .85)), .07)
        s.add((128, 128, 128), [d + rough(P, .08, 4, i) + rough(P, .03, 13, i + 5)]); rig(f'rock_{i}', {'rock': ('world', (0, 0, 0), s.mesh())})

def blocks():
    """Weathered masonry, one unit in each direction."""
    for i in range(4):
        s = Sculpt((-.6,) * 3, (.6,) * 3, .092); P = s.P; r = np.random.default_rng(40 + i); d = block(P, (0, 0, 0), (.5, .5, .5), .07)
        for _ in range(3): c = np.sign(r.normal(size=3)) * .52; c[r.integers(3)] *= r.uniform(-.6, .6); d = cut(d, ball(P, c, r.uniform(.08, .2)) + rough(P, .05, 14, i), .04)
        s.add((128, 128, 128), [d + rough(P, .022, 7, i) + rough(P, .012, 18, i + 7)]); rig(f'block_{i}', {'block': ('world', (0, 0, 0), s.mesh())})

def hero(): body('hero', (222, 142, 88), 0, (112, 62, 38), (150, 52, 34), (92, 44, 34), (255, 194, 61), (24, 200, 180), hero_head)
def brute(): body('brute', (126, 74, 186), 0, (196, 70, 34), (66, 40, 78), (70, 26, 44), (236, 176, 52), (255, 64, 160), brute_head, True)
def run(f): f()
if __name__ == '__main__':
    with Pool(3) as p: p.map(run, [hero, brute, statue, club, rocks, blocks], chunksize=1)
