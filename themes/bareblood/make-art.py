#!/usr/bin/env python3
"""Bareblood art: chunky rendered gunmetal for Glo55, drawn from scratch.

Run from this directory:  python3 make-art.py   (writes art/; needs numpy
and Pillow). Every piece is an original procedural drawing: masks of
ornament (braided thorn vines, curls, bat wings, bosses, gems, roses) on
relief layers, lit and shaded by render.py. Nothing is traced or copied.
"""
import math, os, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from render import Canvas, Metal, Gem, Matte, spiral, bezier, save, SS

ART = os.path.join(HERE, 'art')

# ---------------------------------------------------------------- materials
def mats(focused=True):
    if focused:
        iron = Metal(dark=(8, 6, 10), mid=(86, 80, 94), light=(216, 212, 226), spec=1.0, shin=26, env=0.32, amb=0.12, tint=(238, 230, 248))
        gem = Gem()
    else:
        iron = Metal(dark=(5, 4, 7), mid=(44, 41, 50), light=(112, 109, 120), spec=0.3, shin=20, env=0.2, amb=0.12, tint=(140, 136, 148))
        gem = Gem(deep=(28, 2, 5), body=(80, 8, 15), glow=(120, 30, 34), spec=0.55)
    return {
        'iron': iron,
        'plate': Metal(dark=(5, 3, 6), mid=(34, 29, 38), light=(90, 84, 98), spec=0.2, shin=16, env=0.06, amb=0.14),
        'chrome': Metal(dark=(14, 12, 18), mid=(120, 116, 130), light=(250, 248, 255), spec=1.3, shin=60, env=0.6, amb=0.1, tint=(255, 252, 255)) if focused else
                  Metal(dark=(10, 9, 12), mid=(74, 71, 80), light=(170, 167, 176), spec=0.6, shin=40, env=0.45, amb=0.1, tint=(180, 176, 186)),
        'ruby': gem,
        'membrane': Metal(dark=(5, 3, 7), mid=(36, 31, 42), light=(124, 116, 134), spec=0.6, shin=22, env=0.16, amb=0.1, tint=(190, 180, 200)) if focused else
                    Metal(dark=(4, 3, 5), mid=(24, 22, 27), light=(70, 67, 76), spec=0.25, shin=18, env=0.1, amb=0.1),
        'well': Matte(dark=(10, 3, 6), light=(34, 12, 17), spec=0.05),
        'glass': Matte(dark=(6, 2, 4), light=(26, 10, 14), spec=0.5, shin=30),
    }

# ---------------------------------------------------------------- edge helper
class Edge:
    """Draws one band design for any side: u runs along the side, v inward
    from the window's outer edge."""
    def __init__(self, cv, side, thick):
        self.cv, self.side, self.T = cv, side, thick
    def xy(self, u, v):
        T = self.T
        return {'left': (v, u), 'right': (T - v, u), 'top': (u, v), 'bottom': (u, T - v)}[self.side]
    def m(self):
        return self.cv.mask()
    def poly(self, mk, pts):
        return mk.poly([self.xy(u, v) for u, v in pts])
    def stroke(self, mk, pts, w0, w1=None):
        return mk.stroke([self.xy(u, v) for u, v in pts], w0, w1)
    def circle(self, mk, u, v, r, fill=255):
        x, y = self.xy(u, v); return mk.circle(x, y, r, fill)
    def ring(self, mk, u, v, r, w):
        x, y = self.xy(u, v); return mk.ring(x, y, r, w)
    def band(self, mk, v0, v1, L):
        pts = [(0 - 4, v0), (L + 4, v0), (L + 4, v1), (0 - 4, v1)]
        return self.poly(mk, pts)

def uv_grid(e):
    x, y = e.cv.grid()
    T = e.T
    return {'left': (y, x), 'right': (y, T - x), 'top': (x, y), 'bottom': (x, T - y)}[e.side]

def rope(cv, e, v0, v1, L, base=0.3, twist=8.0):
    """A twisted rope roll between v0 and v1: a tube with diagonal strands
    (`twist` px apart along the side, which must divide the tile length)."""
    mk = e.band(e.m(), v0, v1, L)
    u, v = uv_grid(e)
    r = (v1 - v0) / 2
    t = np.clip(1 - ((v - (v0 + r)) / r) ** 2, 0, 1) ** 0.5
    ph = ((u + (v - v0) * 0.9) / twist) % 1.0
    strand = np.sin(ph * math.pi) ** 0.5
    cv.add_field(mk, t * (0.78 + 0.22 * strand), 'iron', base)

def beads(cv, e, v, L, r=2.5, step=6.0, base=0.25):
    mk = e.m()
    for k in range(int(L / step) + 2):
        e.circle(mk, k * step, v, r)
    cv.add(mk, 'iron', base=base, relief=0.8, profile='dome', width=r * 2)

def braid_band(cv, side, L, T, focused):
    """The side / bottom design: an outer roll, a recessed plate with a braid
    of two thorny vines crossing at a ruby and at an iron boss, curls in the
    lobes, an inner bead moulding, thorns out into the transparent margin."""
    e = Edge(cv, side, T)
    c = 28.5                      # the braid's centre line (v)
    cv.add(e.band(e.m(), 17, 40, L), 'plate', base=0.0, relief=0.12, profile='flat', width=2, rough=0.05)
    for ph, base in ((0, 0.22), (math.pi, 0.3)):
        mk = e.m()
        e.stroke(mk, [(t, c + 6.2 * math.sin(2 * math.pi * t / L + ph)) for t in np.linspace(-6, L + 6, 80)], 3.4)
        for tu in (12, 36, 60, 84):
            v = c + 6.2 * math.sin(2 * math.pi * tu / L + ph)
            dv = 1 if v > c else -1
            e.stroke(mk, [(tu, v), (tu - 2.5, v + dv * 4.5)], 2.2, 0.3)
        cv.add(mk, 'iron', base=base, relief=0.75, width=3.4)
    mk = e.m()
    for cu, sd in ((24, 1), (72, -1)):
        pts = [(u, v) for v, u in spiral(c, cu, 4.6, 0.8, -math.pi / 2 * sd, 1.1 * sd, 40)]
        e.stroke(mk, pts, 2.4, 1.2)
    cv.add(mk, 'iron', base=0.28, relief=0.6, width=2.4)
    cv.add(e.ring(e.m(), 48, c, 6.6, 3.0), 'iron', base=0.4, relief=0.8, width=3)
    cv.add(e.circle(e.m(), 48, c, 5.2), 'ruby', base=0.35, relief=1.3, profile='dome', width=10.4)
    cv.add(e.circle(e.m(), 0, c, 3.6), 'iron', base=0.35, relief=0.6, profile='dome', width=7.2)
    rope(cv, e, 10, 20.5, L)
    cv.add(e.band(e.m(), 37.5, 43, L), 'plate', base=0.08, relief=0.15, width=2)
    beads(cv, e, 40.2, L)
    cv.add(e.band(e.m(), 43, T, L), 'plate', base=0.05, relief=0.1, width=1.5)
    mk = e.m()
    for tu in (24, 72):
        e.poly(mk, [(tu - 4, 11), (tu + 1.5, 0.5), (tu + 4, 11)])
    cv.add(mk, 'iron', base=0.3, relief=0.5, width=4)

def piece_side(side, focused):
    L, T = 96, 44
    if side in ('left', 'right'):
        cv = Canvas(T, L, wrap=(True, False))
    else:
        cv = Canvas(L, T, wrap=(False, True))
    braid_band(cv, side, L, T, focused)
    return cv.render(mats(focused))

# The top band: 90 tall. v 0..24 is margin for the crowns of thorns, the
# orbs and the bat wing to break the outline into, 24..35 the rope roll,
# then a deep plate with a big braid (two vines crossing at a large ruby and
# a boss) and the bead moulding at 75..82.
TOP = 90
def piece_top(focused):
    L, T = 96, TOP
    cv = Canvas(L, T, wrap=(False, True))
    e = Edge(cv, 'top', T)
    c = 56.0
    cv.add(e.band(e.m(), 32, 80, L), 'plate', base=0.0, relief=0.12, profile='flat', width=2, rough=0.05)
    for ph, base in ((0, 0.22), (math.pi, 0.3)):
        mk = e.m()
        e.stroke(mk, [(t, c + 13 * math.sin(2 * math.pi * t / L + ph)) for t in np.linspace(-6, L + 6, 90)], 4.6)
        for tu in (10, 38, 58, 86):
            v = c + 13 * math.sin(2 * math.pi * tu / L + ph)
            dv = 1 if v > c else -1
            e.stroke(mk, [(tu, v), (tu - 3, v + dv * 6)], 2.8, 0.3)
        cv.add(mk, 'iron', base=base, relief=0.8, width=4.6)
    mk = e.m()
    for cu, sd in ((24, 1), (72, -1)):
        e.stroke(mk, spiral(cu, c, 9.5, 1.2, math.pi * (0.5 if sd > 0 else -0.5), 1.25 * sd, 60), 3.4, 1.6)
    cv.add(mk, 'iron', base=0.28, relief=0.7, width=3.4)
    cv.add(e.ring(e.m(), 48, c, 9.2, 3.6), 'iron', base=0.45, relief=0.9, width=3.6)
    cv.add(e.circle(e.m(), 48, c, 7.4), 'ruby', base=0.4, relief=1.5, profile='dome', width=14.8)
    cv.add(e.circle(e.m(), 0, c, 5.0), 'iron', base=0.4, relief=0.8, profile='dome', width=10)
    rope(cv, e, 24, 35.5, L)
    cv.add(e.band(e.m(), 75.5, 82, L), 'plate', base=0.08, relief=0.15, width=2)
    beads(cv, e, 78.8, L, r=2.8)
    cv.add(e.band(e.m(), 82, T, L), 'plate', base=0.05, relief=0.1, width=1.5)
    mk = e.m()       # a crown of three thorns over every ruby
    for du, dh, w in ((0, 22, 6.0), (-8, 13, 4.4), (8, 13, 4.4)):
        u = 48 + du
        e.poly(mk, [(u - w / 2, 27), (u + du * 0.08, 27 - dh), (u + w / 2, 27)])
    cv.add(mk, 'iron', base=0.3, relief=0.6, width=4.4)
    return cv.render(mats(focused))

# ---------------------------------------------------------------- ornaments
def bat_wing(cv, f, L, S, focused, base=0.45):
    """A bat wing in local coordinates mapped to the piece by f(x, y): the
    arm lies along +x on the band (shoulder at 0,0), the fingers fan up to
    -y, and between the claw tips the membrane's scalloped edges make the
    outline. Each membrane panel is its own pillow, so it creases at every
    bone; the bones are tubes, with a hooked thumb claw at the wrist."""
    wrist = (0.26 * L, -0.22 * S)
    tips = [(0.22 * L, -1.0 * S), (0.5 * L, -0.98 * S), (0.76 * L, -0.66 * S), (1.0 * L, -0.12 * S)]
    def scallop(a, b, depth=0.36, n=16):
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        cx, cy = mx + (wrist[0] - mx) * depth, my + (wrist[1] - my) * depth
        return [((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * cx + t * t * b[0],
                 (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * cy + t * t * b[1]) for t in np.linspace(0, 1, n)]
    root = (0.9 * L, 0.16 * S)
    panels = [[(0, 0.1 * S)] + bezier((0, 0.1 * S), (-0.04 * L, -0.4 * S), (0.08 * L, -0.85 * S), tips[0], 14)[1:] + [wrist],
              [wrist] + scallop(tips[0], tips[1]),
              [wrist] + scallop(tips[1], tips[2]),
              [wrist] + scallop(tips[2], tips[3]),
              [wrist, tips[3], root, (0.12 * L, 0.18 * S)]]
    for pn in panels:
        mem = cv.mask().poly([f(x, y) for x, y in pn])
        cv.add(mem, 'membrane', base=base, relief=0.45, profile='flat', width=6)
    bones = cv.mask()
    bones.stroke([f(x, y) for x, y in bezier((0, 0), (0.08 * L, 0.05 * S), (0.18 * L, -0.05 * S), wrist, 12)], 6.0, 4.4)
    for t in tips:
        mx, my = (wrist[0] + t[0]) / 2, (wrist[1] + t[1]) / 2
        bones.stroke([f(x, y) for x, y in bezier(wrist, (mx - 0.04 * L, my + 0.05 * S), (mx + (t[0] - mx) * 0.6, my + (t[1] - my) * 0.7 - 0.05 * S), t, 16)], 3.4, 0.8)
    bones.stroke([f(x, y) for x, y in [wrist, (wrist[0] - 0.12 * L, wrist[1] - 0.42 * S), (wrist[0] - 0.2 * L, wrist[1] - 0.46 * S)]], 3.6, 0.6)
    cv.add(bones, 'iron', base=base + 0.12, relief=0.85, width=3.8)
    cv.add(cv.mask().circle(*f(*wrist), 3.8), 'iron', base=base + 0.18, relief=0.8, profile='dome', width=7.6)

def quatrefoil_boss(cv, cx, cy, r, gem_r, spikes=True):
    """A cast quatrefoil boss with a ruby in a ring, thorn spikes on the diagonals."""
    if spikes:
        sp = cv.mask()
        for a in (45, 135, 225, 315):
            ang = math.radians(a)
            ux, uy = math.cos(ang), math.sin(ang)
            px, py = -uy, ux
            b = r * 1.25
            sp.poly([(cx + ux * b * 0.6 + px * 3.2, cy + uy * b * 0.6 + py * 3.2),
                     (cx + ux * (b + r * 0.95), cy + uy * (b + r * 0.95)),
                     (cx + ux * b * 0.6 - px * 3.2, cy + uy * b * 0.6 - py * 3.2)])
        cv.add(sp, 'iron', base=0.45, relief=0.6, width=4)
    q = cv.mask()
    d = r * 0.78
    for ox, oy in ((d, 0), (-d, 0), (0, d), (0, -d)):
        q.circle(cx + ox, cy + oy, r * 0.62)
    q.circle(cx, cy, r * 0.95)
    cv.add(q, 'iron', base=0.5, relief=0.7, profile='flat', width=r * 0.5, rough=0.03)
    cv.add(cv.mask().ring(cx, cy, gem_r + 1.6, 3.2), 'iron', base=0.65, relief=0.8, width=3.2)
    cv.add(cv.mask().circle(cx, cy, gem_r), 'ruby', base=0.6, relief=1.6, profile='dome', width=gem_r * 2)

def thorn_branch(cv, pts, w0, w1, thorns, seed, base=0.5, length=5.0):
    """A thorny iron branch along pts with `thorns` spikes off alternate sides."""
    br = cv.mask().stroke(pts, w0, w1)
    rng = np.random.default_rng(seed)
    n = len(pts)
    for k in range(thorns):
        i = int((k + 0.5) / thorns * (n - 2)) + 1
        (x0, y0), (x1, y1) = pts[i - 1], pts[i + 1]
        dx, dy = x1 - x0, y1 - y0
        Ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / Ln, dx / Ln
        sd = 1 if k % 2 else -1
        x, y = pts[i]
        ln = length * (0.8 + 0.4 * rng.random())
        br.stroke([(x, y), (x + sd * nx * ln + dx / Ln * ln * 0.5, y + sd * ny * ln + dy / Ln * ln * 0.5)], 2.6, 0.3)
    cv.add(br, 'iron', base=base, relief=0.75, width=w0)

def band_region(w, h, sides):
    """1x bool array of where the frame bands are opaque (for baked shadows)."""
    r = np.zeros((h, w), dtype=bool)
    for x0, y0, x1, y1 in sides:
        r[max(0, y0):max(0, y1), max(0, x0):max(0, x1)] = True
    return r

DROP = (3, 4, 2.5, 0.75)

def piece_corner_tl(focused):
    W, H = 150, 150
    cv = Canvas(W, H)
    thorn_branch(cv, bezier((22, 66), (4, 92), (38, 112), (20, 146), 30), 4.6, 2.2, 6, 11)
    cv.add(cv.mask().stroke(spiral(30, 140, 6, 1.4, -math.pi / 2, -1.1, 30), 2.8, 1.4), 'iron', base=0.5, relief=0.7, width=2.8)
    bat_wing(cv, lambda x, y: (40 + x, 36 + y), 118, 35, focused)
    quatrefoil_boss(cv, 27, 54, 16, 9.0)
    reg = band_region(W, H, [(0, 24, W, TOP), (10, 0, 44, H)])
    return cv.render(mats(focused), drop=DROP + (reg,))

ORB_Y = 34          # the orbs' centre line (on the rope)
def piece_corner_tr(focused):
    W, H = 230, 150
    cv = Canvas(W, H)
    X = lambda x: W - x
    thorn_branch(cv, [(X(x), y) for x, y in bezier((22, 66), (4, 92), (38, 112), (20, 146), 30)], 4.6, 2.2, 6, 12)
    cv.add(cv.mask().stroke([(X(x), y) for x, y in spiral(30, 140, 6, 1.4, -math.pi / 2, -1.1, 30)], 2.8, 1.4), 'iron', base=0.5, relief=0.7, width=2.8)
    # the chrome pipe the orbs sit on, from a spear finial to the boss
    y = ORB_Y
    cv.add(cv.mask().stroke([(20, y), (W - 30, y)], 11), 'chrome', base=0.45, relief=0.9, width=11)
    cv.add(cv.mask().poly([(1, y), (16, y - 7), (12.5, y), (16, y + 7)]), 'chrome', base=0.5, relief=0.7, width=4)
    cv.add(cv.mask().circle(19, y, 6.4), 'chrome', base=0.55, relief=0.9, profile='dome', width=12.8)
    col = cv.mask()
    for cx in (W - 165, W - 127, W - 89, W - 51):
        col.rect(cx - 3, y - 7.5, cx + 3, y + 7.5)
    cv.add(col, 'chrome', base=0.6, relief=0.8, width=6)
    quatrefoil_boss(cv, X(27), 54, 16, 9.0)
    reg = band_region(W, H, [(0, 24, W, TOP), (W - 44, 0, W - 10, H)])
    return cv.render(mats(focused), drop=DROP + (reg,))

def piece_corner_b(focused, right):
    W, H = 110, 110
    cv = Canvas(W, H)
    X = (lambda x: W - x) if right else (lambda x: x)
    thorn_branch(cv, [(X(x), y) for x, y in bezier((34, 84), (60, 104), (82, 74), (106, 90), 30)], 4.4, 2.2, 6, 3 + right)
    thorn_branch(cv, [(X(x), y) for x, y in bezier((22, 70), (2, 48), (36, 30), (20, 4), 30)], 4.4, 2.2, 6, 5 + right)
    cu = cv.mask().stroke([(X(x), y) for x, y in spiral(98, 84, 7, 1.5, math.pi, -1.1, 30)], 2.8, 1.4)
    cu.stroke([(X(x), y) for x, y in spiral(24, 10, 7, 1.5, math.pi / 2, 1.1, 30)], 2.8, 1.4)
    cv.add(cu, 'iron', base=0.5, relief=0.7, width=2.8)
    quatrefoil_boss(cv, X(27), 83, 12, 6.8)
    reg = band_region(W, H, [(0, H - 44, W, H - 10), (X(44) if right else 10, 0, X(10) if right else 44, H)])
    return cv.render(mats(focused), drop=DROP + (reg,))

def heart_pts(cx, cy, s, n=60):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        out.append((cx + x * s / 32, cy + y * s / 32))
    return out

def piece_pendant(focused):
    W, H = 76, 54
    cv = Canvas(W, H)
    cx, cy = 38, 26
    # thorn crown round the heart
    ring = cv.mask().ring(cx, cy, 15.5, 4.2)
    for k in range(10):
        a = 2 * math.pi * k / 10 + 0.3
        ring.stroke([(cx + 15.5 * math.cos(a), cy + 15.5 * math.sin(a)),
                     (cx + 22 * math.cos(a + 0.25), cy + 22 * math.sin(a + 0.25))], 2.8, 0.3)
    cv.add(ring, 'iron', base=0.5, relief=0.8, width=4.2)
    drop = cv.mask().poly([(cx - 5, cy + 16), (cx, H - 1), (cx + 5, cy + 16)])
    cv.add(drop, 'iron', base=0.45, relief=0.7, width=5)
    cv.add(cv.mask().poly(heart_pts(cx, cy + 1, 23)), 'ruby', base=0.55, relief=1.5, profile='dome', width=16)
    reg = band_region(W, H, [(0, H - 44, W, H - 10)])
    return cv.render(mats(focused), drop=DROP + (reg,))

def piece_well(focused):
    W, H = 200, 38
    cv = Canvas(W, H)
    def shape(inset):
        a = 16 - inset * 0.3
        return [(inset + 2, H / 2), (a + inset, inset + 2), (W - a - inset, inset + 2), (W - inset - 2, H / 2),
                (W - a - inset, H - inset - 2), (a + inset, H - inset - 2)]
    cv.add(cv.mask().poly(shape(0)), 'iron', base=0.45, relief=0.8, profile='flat', width=6)
    cv.add(cv.mask().poly(shape(5)), 'well', base=0.15, relief=0.15, profile='flat', width=3)
    return cv.render(mats(focused), drop=DROP + (None,))

GLYPHS = {
    'collapse':   [(-6, -1.6, 6, 1.6)],
    'fullscreen': [(-6.5, -7, 6.5, -4.2), (-5, -7, -2.4, 6.5), (2.4, -7, 5, 6.5), (-6.5, 4.8, -0.8, 6.8), (0.8, 4.8, 6.5, 6.8)],
    'close':      [(-1.5, -8.5, 1.5, 8.5), (-6, -4.6, 6, -1.8)],
}

def piece_orb(kind, focused, mode):
    """A chrome orb button, 36x36: chrome rim, dark glass centre, a white
    glyph (- / Pi / dagger); hover lights the glass blood red, pressed
    sinks it."""
    S = 36
    cv = Canvas(S, S)
    c = S / 2
    m = mats(focused)
    rim = 'chrome' if mode != 'pressed' else 'iron'
    cv.add(cv.mask().circle(c, c, 17), rim, base=0.0, relief=1.0, profile='dome', width=10)
    centre = 'glass' if mode == 'idle' else 'ruby'
    cv.add(cv.mask().circle(c, c, 11.2), centre, base=0.1 if mode != 'pressed' else 0.0, relief=0.7, profile='dome', width=22)
    g = cv.mask()
    off = 0.6 if mode == 'pressed' else 0
    for x0, y0, x1, y1 in GLYPHS[kind]:
        g.rect(c + x0 + off, c + y0 + off, c + x1 + off, c + y1 + off)
    bright = (236, 232, 242) if focused or mode != 'idle' else (150, 146, 156)
    m['glyph'] = Matte(dark=tuple(int(v * 0.7) for v in bright), light=bright, spec=0.2)
    cv.add(g, 'glyph', base=0.9, relief=0.25, profile='flat', width=1.5)
    return cv.render(m)

# ---------------------------------------------------------------- toolbar
BAR = 64            # the top bar: 0..52 the band, 52..64 hanging finials (shaped)

def arch_pts(x0, x1, spring, apex=0, n=20):
    """a pointed (two-centred) arch from x0 to x1, springing at y=spring:
    each side is an arc of radius 0.86 x the span centred on the other side."""
    w = x1 - x0
    r = w * 0.86
    top = math.acos((r - w / 2) / r)          # where the two arcs meet
    left = [(x0 + r - r * math.cos(top * i / n), spring - r * math.sin(top * i / n)) for i in range(n + 1)]
    right = [(x1 - r + r * math.cos(top * (1 - i / n)), spring - r * math.sin(top * (1 - i / n))) for i in range(n + 1)]
    return left + right

def piece_tb_band():
    L, T = 128, BAR
    cv = Canvas(L, T, wrap=(False, True))
    e = Edge(cv, 'top', T)
    cv.add(e.band(e.m(), 8, 46, L), 'plate', base=0.0, relief=0.12, profile='flat', width=2, rough=0.05)
    lan = cv.mask()
    for x0 in (0, 64):
        lan.poly(arch_pts(x0 + 9, x0 + 55, 30, 0) + [(x0 + 55, 44), (x0 + 9, 44)])
    cv.add(lan, 'glass', base=0.02, relief=0.1, profile='flat', width=2)
    tr = cv.mask()
    for x0 in (0, 64):
        tr.stroke(arch_pts(x0 + 6, x0 + 58, 30, 0), 3.6)
        tr.stroke([(x0 + 32, 44), (x0 + 32, 24)], 2.6)              # mullion
        tr.stroke(arch_pts(x0 + 11, x0 + 31, 32, 0), 2.2)           # sub-arches
        tr.stroke(arch_pts(x0 + 33, x0 + 53, 32, 0), 2.2)
        tr.ring(x0 + 32, 18.5, 4.6, 2.2)                            # an oculus
    cv.add(tr, 'iron', base=0.25, relief=0.75, width=3.4)
    col = cv.mask()
    for x0 in (0, 64, 128):
        col.rect(x0 - 3.5, 10, x0 + 3.5, 46)
    cv.add(col, 'iron', base=0.3, relief=0.9, width=7)
    gem = cv.mask()
    for x0 in (0, 64, 128):
        gem.circle(x0, 27, 3.6)
    cv.add(gem, 'ruby', base=0.45, relief=1.2, profile='dome', width=7.2)
    rope(cv, e, 1, 10, L)
    rope(cv, e, 42, 52, L)
    fin = cv.mask()                  # a hanging finial under every column
    for x0 in (0, 64, 128):
        fin.poly([(x0 - 5, 50), (x0, 63), (x0 + 5, 50)])
        fin.circle(x0, 53.5, 3.6)
    for x0 in (32, 96):
        fin.poly([(x0 - 3, 50), (x0, 58), (x0 + 3, 50)])
    cv.add(fin, 'iron', base=0.35, relief=0.7, width=5)
    return cv.render(mats(True))

def piece_tb_cap(right):
    W, H = 72, BAR
    cv = Canvas(W, H)
    X = (lambda x: W - x) if right else (lambda x: x)
    cv.add(cv.mask().poly([(X(0), 0), (X(60), 0), (X(60), 52), (X(0), 52)]), 'plate', base=0.0, relief=0.15, profile='flat', width=3)
    rp = cv.mask().poly([(X(0), 1), (X(64), 1), (X(64), 10), (X(0), 10)]).poly([(X(0), 42), (X(64), 42), (X(64), 52), (X(0), 52)])
    cv.add(rp, 'iron', base=0.3, relief=0.9, width=9)
    rp2 = cv.mask().poly([(X(2), 0), (X(14), 0), (X(14), 52), (X(2), 52)])
    cv.add(rp2, 'iron', base=0.35, relief=1.0, width=12)
    quatrefoil_boss(cv, X(38), 26, 20, 10.5)
    cv.add(cv.mask().poly([(X(32), 50), (X(38), 64), (X(44), 50)]), 'iron', base=0.4, relief=0.7, width=5)
    return cv.render(mats(True))

def piece_tb_medallion():
    W, H = 260, BAR
    cv = Canvas(W, H)
    cx, cy = W / 2, 30
    bat_wing(cv, lambda x, y: (cx + 24 + x, cy + 8 + y * 0.9), 100, 30, True)
    bat_wing(cv, lambda x, y: (cx - 24 - x, cy + 8 + y * 0.9), 100, 30, True)
    cv.add(cv.mask().circle(cx, cy, 29), 'iron', base=0.45, relief=0.6, profile='flat', width=8)
    cv.add(cv.mask().circle(cx, cy, 24), 'glass', base=0.4, relief=0.1, profile='flat', width=2)
    tr = cv.mask().ring(cx, cy, 24, 3.2)
    for k in range(6):                       # six-petal tracery
        a = 2 * math.pi * k / 6 - math.pi / 2
        tr.ring(cx + 12.5 * math.cos(a), cy + 12.5 * math.sin(a), 8.0, 2.4)
    cv.add(tr, 'iron', base=0.55, relief=0.8, width=3)
    cv.add(cv.mask().ring(cx, cy, 8.5, 3), 'iron', base=0.65, relief=0.9, width=3)
    cv.add(cv.mask().circle(cx, cy, 7.4), 'ruby', base=0.6, relief=1.6, profile='dome', width=14.8)
    dr = cv.mask().poly([(cx - 6, cy + 26), (cx, H - 1), (cx + 6, cy + 26)])
    cv.add(dr, 'iron', base=0.5, relief=0.7, width=5)
    return cv.render(mats(True), drop=(3, 4, 2.5, 0.75, band_region(W, H, [(0, 0, W, 52)])))

def piece_tb_plate():
    W, H = 160, 50
    cv = Canvas(W, H)
    def shape(i):
        a = 14 - i * 0.3
        return [(i + 1, H / 2), (a + i, i + 1), (W - a - i, i + 1), (W - i - 1, H / 2), (W - a - i, H - i - 1), (a + i, H - i - 1)]
    cv.add(cv.mask().poly(shape(0)), 'iron', base=0.45, relief=0.6, profile='flat', width=5)
    cv.add(cv.mask().poly(shape(5)), 'well', base=0.15, relief=0.15, profile='flat', width=3)
    return cv.render(mats(True), drop=(3, 4, 2.5, 0.75, band_region(W, H, [(0, 0, W, 52 - 1)])))

def piece_ws(mode):
    """A workspace orb, 40x40: chrome rim, glass centre for the numeral;
    the active one is a glowing ruby."""
    S = 40
    cv = Canvas(S, S)
    c = S / 2
    m = mats(mode != 'idle')
    cv.add(cv.mask().circle(c, c, 19), 'chrome' if mode != 'pressed' else 'iron', base=0.0, relief=1.0, profile='dome', width=10)
    centre = {'idle': 'glass', 'hover': 'glass', 'active': 'ruby', 'pressed': 'ruby'}[mode]
    if mode == 'hover':
        m['glass'] = Matte(dark=(30, 6, 10), light=(84, 22, 30), spec=0.5, shin=30)
    if mode == 'active':
        m['ruby'] = Gem(deep=(80, 0, 10), body=(190, 16, 30), glow=(255, 90, 90))
    cv.add(cv.mask().circle(c, c, 13), centre, base=0.1, relief=0.6, profile='dome', width=26)
    return cv.render(m)

def piece_ws_dot():
    cv = Canvas(8, 8)
    cv.add(cv.mask().circle(4, 4, 3), 'ruby', base=0.0, relief=1.2, profile='dome', width=6)
    return cv.render(mats(True))

# ---------------------------------------------------------------- the crest
CREST_H = 96
def piece_crest():
    """The original Bareblood crest for the bottom bar: a ruby heart in a
    crown of thorns, iron bat wings spread either side, a cross finial over
    it and a blood-drop spike under it."""
    W, H = 300, CREST_H
    cv = Canvas(W, H)
    cx, cy = W / 2, 50
    bat_wing(cv, lambda x, y: (cx + 22 + x, cy + 10 + y * 1.15), 118, 38, True)
    bat_wing(cv, lambda x, y: (cx - 22 - x, cy + 10 + y * 1.15), 118, 38, True)
    crown = cv.mask().ring(cx, cy, 27, 5.5)
    for k in range(14):
        a = 2 * math.pi * k / 14 + 0.2
        crown.stroke([(cx + 27 * math.cos(a), cy + 27 * math.sin(a)),
                      (cx + 37 * math.cos(a + 0.22), cy + 37 * math.sin(a + 0.22))], 3.2, 0.3)
    cv.add(crown, 'iron', base=0.5, relief=0.9, width=5.5)
    cross = cv.mask().rect(cx - 2.6, 0.5, cx + 2.6, 26).rect(cx - 9, 7, cx + 9, 12)
    cv.add(cross, 'iron', base=0.45, relief=0.8, width=5)
    sp = cv.mask().poly([(cx - 7, cy + 30), (cx, H - 1), (cx + 7, cy + 30)])
    cv.add(sp, 'iron', base=0.45, relief=0.8, width=6)
    cv.add(cv.mask().circle(cx, H - 18, 4.5), 'ruby', base=0.6, relief=1.3, profile='dome', width=9)
    cv.add(cv.mask().poly(heart_pts(cx, cy + 2, 44)), 'ruby', base=0.6, relief=1.7, profile='dome', width=30)
    return cv.render(mats(True))

# ---------------------------------------------------------------- wallpaper
# A 9-slice (background_scale = "frame", background_slice = 240 all round):
# 240 px corners copied 1:1 and a 256 px middle that repeats along every
# side and over the centre, so the border fits any screen. The centre is
# grain and a red glow that depends only on the distance from the edge, so
# the repeat never shows a seam; an iron clamp sits on each corner's inner
# end, where the repeating strip meets it at whatever phase the screen size
# gives.
WP_C, WP_M = 240, 256
WP = WP_C * 2 + WP_M
BORDER = 100        # the strips' rendered depth from the screen edge

def petals(cv, cx, cy, r, rot, mat='petal'):
    """A rose seen from above: two rings of cupped petals and a spiral heart."""
    for ring_r, n, pr, base, off in ((0.62, 5, 0.52, 0.3, 0.0), (0.36, 4, 0.42, 0.45, 0.6)):
        for k in range(n):
            a = rot + off + 2 * math.pi * k / n
            cv.add(cv.mask().circle(cx + r * ring_r * math.cos(a), cy + r * ring_r * math.sin(a), r * pr),
                   mat, base=base + 0.02 * k, relief=0.5, profile='dome', width=r * pr * 1.6)
    cv.add(cv.mask().circle(cx, cy, r * 0.3), mat, base=0.6, relief=0.5, profile='dome', width=r * 0.5)
    cv.add(cv.mask().stroke(spiral(cx, cy, r * 0.28, 0.6, rot, 1.4, 30), 1.6, 0.8), 'petal_dark', base=0.75, relief=0.2, width=1.6)

def leaf(cv, x, y, ang, ln, wd):
    ux, uy = math.cos(ang), math.sin(ang)
    px, py = -uy, ux
    pts = []
    for i in range(13):
        t = i / 12
        w = math.sin(t * math.pi) * wd * (1 - 0.3 * t)
        pts.append((x + ux * ln * t + px * w, y + uy * ln * t + py * w))
    for i in range(12, -1, -1):
        t = i / 12
        w = math.sin(t * math.pi) * wd * (1 - 0.3 * t)
        pts.append((x + ux * ln * t - px * w, y + uy * ln * t - py * w))
    m = cv.mask().poly(pts)
    cv.add(m, 'iron_dark', base=0.35, relief=0.5, profile='flat', width=wd)
    cv.add(cv.mask().stroke([(x, y), (x + ux * ln * 0.9, y + uy * ln * 0.9)], 1.2, 0.4), 'iron_dark', base=0.45, relief=0.3, width=1.2)

def wp_mats():
    m = mats(True)
    m['iron'] = Metal(dark=(6, 5, 8), mid=(66, 61, 72), light=(176, 172, 186), spec=0.8, shin=24, env=0.26, amb=0.12, tint=(210, 202, 220))
    m['petal'] = Matte(dark=(34, 0, 5), light=(184, 16, 32), spec=0.35, shin=16, amb=0.12)
    m['petal_dark'] = Matte(dark=(30, 0, 4), light=(90, 6, 14), spec=0.1)
    m['iron_dark'] = Metal(dark=(6, 5, 8), mid=(52, 48, 58), light=(150, 146, 160), spec=0.6, shin=22, env=0.2, amb=0.12)
    return m

def strip_ornament(cv, e, L, u0=0.0):
    """What runs along every screen edge (u along it, v in from it)."""
    cv.add(e.band(e.m(), 0, 70, L), 'plate', base=0.0, relief=0.1, profile='flat', width=2, rough=0.06)
    for k, (amp, ph, base) in enumerate(((11, 0.0, 0.25), (9, math.pi * 0.8, 0.32))):
        pts = [(t, 42 + amp * math.sin(2 * math.pi * (t + u0) / WP_M * 2 + ph)) for t in np.linspace(-8, L + 8, 140)]
        mk = e.m()
        e.stroke(mk, pts, 4.0)
        for j in range(10):
            tu = (j + 0.5) * WP_M / 10 + k * 9
            v = 42 + amp * math.sin(2 * math.pi * (tu + u0) / WP_M * 2 + ph)
            sd = 1 if j % 2 else -1
            e.stroke(mk, [(tu, v), (tu + 3, v + sd * 7)], 2.8, 0.3)
        cv.add(mk, 'iron_dark' if k else 'iron', base=base, relief=0.8, width=4.0)
    rope(cv, e, 3, 19, L, twist=8.0)
    cv.add(e.band(e.m(), 63, 72, L), 'iron', base=0.3, relief=1.0, width=9)
    mk = e.m()
    for tu in (64, 192):
        e.poly(mk, [(tu - 4, 70), (tu, 86), (tu + 4, 70)])
    cv.add(mk, 'iron', base=0.3, relief=0.6, width=4)

def strip_jewels(cv, e, L):
    # a ruby boss and a rose with leaves in every repeat
    x, y = e.xy(0, 41)
    quatrefoil_boss(cv, x, y, 11, 6.0, spikes=False)
    for du, dv, ang in ((-20, -6, math.pi + 0.5), (22, 6, -0.4), (-14, 12, math.pi - 0.6)):
        lx, ly = e.xy(128 + du * 0.4, 41 + dv * 0.4)
        tx, ty = e.xy(128 + du, 41 + dv)
        leaf(cv, lx, ly, math.atan2(ty - ly, tx - lx), 18, 5.5)
    x, y = e.xy(128, 41)
    petals(cv, x, y, 15, 0.4)

def piece_wp_strip(side):
    L = WP_M
    if side in ('top', 'bottom'):
        cv = Canvas(L, BORDER, wrap=(False, True))
    else:
        cv = Canvas(BORDER, L, wrap=(True, False))
    e = Edge(cv, side, BORDER)
    strip_ornament(cv, e, L)
    strip_jewels(cv, e, L)
    return cv.render(wp_mats(), shadow_len=9)

def piece_wp_corner(hside, vside):
    C = WP_C
    cv = Canvas(C, C)
    eh = Edge(cv, hside, C)
    ev = Edge(cv, vside, C)
    right, bottom = vside == 'right', hside == 'bottom'
    X = (lambda x: C - x) if right else (lambda x: x)
    Y = (lambda y: C - y) if bottom else (lambda y: y)
    # the plates and the inner rods of both arms
    for e in (eh, ev):
        cv.add(e.band(e.m(), 0, 70, C), 'plate', base=0.0, relief=0.1, profile='flat', width=2, rough=0.06)
    # thorn vines from the corner boss out along each arm, roses on them
    for k, e in enumerate((eh, ev)):
        along = (lambda t: C - t) if (e is eh and right) or (e is ev and bottom) else (lambda t: t)
        pts = [e.xy(along(t), 42 + 10 * math.sin(t / 30.0 + k)) for t in np.linspace(40, 220, 60)]
        thorn_branch(cv, pts, 4.4, 2.4, 9, 21 + k, base=0.25, length=7)
        pts = [e.xy(along(t), 38 - 9 * math.sin(t / 26.0 + k)) for t in np.linspace(56, 214, 60)]
        thorn_branch(cv, pts, 3.4, 1.8, 8, 31 + k, base=0.3, length=6)
    for e in (eh, ev):
        cv.add(e.band(e.m(), 63, 72, C), 'iron', base=0.3, relief=1.0, width=9)
    for e in (eh, ev):
        rope(cv, e, 3, 19, C, twist=8.0)
    for k, e in enumerate((eh, ev)):
        along = (lambda t: C - t) if (e is eh and right) or (e is ev and bottom) else (lambda t: t)
        for t, r, rot in ((150, 17, 0.2 + k), (112, 11, 1.1 + k)):
            x, y = e.xy(along(t), 41)
            for ang in (0.6, 2.4, 4.0):
                leaf(cv, x, y, ang + k, r + 9, r * 0.36)
            petals(cv, x, y, r, rot)
        # the clamp where the repeating strip meets this corner
        cl = e.m()
        e.poly(cl, [(along(C - 17), -2), (along(C - 3), -2), (along(C - 3), 76), (along(C - 17), 76)])
        cv.add(cl, 'iron', base=0.5, relief=0.8, profile='flat', width=6)
        bolt = e.m()
        for v in (11, 41, 68):
            e.circle(bolt, along(C - 10), v, 2.8)
        cv.add(bolt, 'iron', base=0.7, relief=0.7, profile='dome', width=5.6)
    # the corner: a great boss with a ruby, thorn spikes, a cluster of roses
    quatrefoil_boss(cv, X(46), Y(46), 34, 15)
    for (dx, dy, r, rot) in ((84, 30, 13, 0.3), (30, 84, 13, 1.7), (76, 76, 16, 0.9)):
        x, y = X(dx), Y(dy)
        for ang in (0.2, 1.9, 3.7, 5.0):
            leaf(cv, x, y, ang + rot, r + 8, r * 0.38)
        petals(cv, x, y, r, rot)
    return cv.render(wp_mats(), shadow_len=9)

def wallpaper_base():
    """Grain and an edge glow as a 736x736 RGB array: g(distance) per axis,
    joined like a screen blend, constant in the repeating middle."""
    n = WP
    idx = np.arange(n)
    d = np.where(idx < WP_C, idx, np.where(idx >= n - WP_C, n - 1 - idx, WP_C)).astype(float)
    g = np.exp(-np.maximum(d - 70, 0) / 55.0) * (d >= 60)
    gx, gy = g[None, :], g[:, None]
    G = 1 - (1 - gx) * (1 - gy)
    base = np.array([17, 6, 9.0]); glow = np.array([70, 14, 22.0])
    rgb = base + (glow - base) * G[..., None]
    rng = np.random.default_rng(66)
    grain = rng.normal(0, 2.2, (n, n))
    # the grain repeats with the middle, so every middle tile is the same
    m0 = WP_C
    tile = grain[m0:m0 + WP_M, m0:m0 + WP_M]
    for y0 in range(m0 - WP_M, n, WP_M):
        for x0 in range(m0 - WP_M, n, WP_M):
            ys = slice(max(y0, 0), min(y0 + WP_M, n)); xs = slice(max(x0, 0), min(x0 + WP_M, n))
            grain[ys, xs] = tile[ys.start - y0:ys.stop - y0, xs.start - x0:xs.stop - x0]
    rgb = rgb + grain[..., None] * np.array([1.0, 0.45, 0.55])
    return np.clip(rgb, 0, 255).astype(np.uint8)

def piece_wallpaper():
    n, C, M = WP, WP_C, WP_M
    img = Image.fromarray(wallpaper_base(), 'RGB').convert('RGBA')
    st = lambda side: Image.fromarray(piece_wp_strip(side), 'RGBA')
    img.alpha_composite(st('top'), (C, 0))
    img.alpha_composite(st('bottom'), (C, n - BORDER))
    img.alpha_composite(st('left'), (0, C))
    img.alpha_composite(st('right'), (n - BORDER, C))
    for hs in ('top', 'bottom'):
        for vs in ('left', 'right'):
            img.alpha_composite(Image.fromarray(piece_wp_corner(hs, vs), 'RGBA'),
                                (0 if vs == 'left' else n - C, 0 if hs == 'top' else n - C))
    return np.asarray(img.convert('RGB').convert('RGBA'))

def main():
    for st in ('focused', 'unfocused'):
        os.makedirs(os.path.join(ART, st), exist_ok=True)
        f = st == 'focused'
        out = lambda name: os.path.join(ART, st, name)
        save(piece_side('left', f), out('side-left.png'))
        save(piece_side('right', f), out('side-right.png'))
        save(piece_side('bottom', f), out('bottom.png'))
        save(piece_top(f), out('top.png'))
        save(piece_corner_tl(f), out('corner-tl.png'))
        save(piece_corner_tr(f), out('corner-tr.png'))
        save(piece_corner_b(f, False), out('corner-bl.png'))
        save(piece_corner_b(f, True), out('corner-br.png'))
        save(piece_pendant(f), out('pendant.png'))
        save(piece_well(f), out('well.png'))
        for k in GLYPHS:
            save(piece_orb(k, f, 'idle'), out(f'btn-{k}.png'))
    for k in GLYPHS:
        save(piece_orb(k, True, 'hover'), os.path.join(ART, f'btn-{k}-hover.png'))
        save(piece_orb(k, True, 'pressed'), os.path.join(ART, f'btn-{k}-pressed.png'))
    save(piece_tb_band(), os.path.join(ART, 'tb-band.png'))
    save(piece_tb_cap(False), os.path.join(ART, 'tb-cap-left.png'))
    save(piece_tb_cap(True), os.path.join(ART, 'tb-cap-right.png'))
    save(piece_tb_medallion(), os.path.join(ART, 'tb-medallion.png'))
    save(piece_tb_plate(), os.path.join(ART, 'tb-plate.png'))
    for mode in ('idle', 'hover', 'active', 'pressed'):
        save(piece_ws(mode), os.path.join(ART, f'ws-{mode}.png'))
    save(piece_ws_dot(), os.path.join(ART, 'ws-dot.png'))
    save(piece_crest(), os.path.join(ART, 'crest.png'))
    save(piece_wallpaper(), os.path.join(ART, 'desktop.png'))
    print('bareblood art written')

if __name__ == '__main__':
    main()
