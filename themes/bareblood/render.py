"""Rendered-metal toolkit for the Bareblood art (numpy + Pillow only).

Ornament is drawn as coverage masks at SS x the final resolution, each mask
on its own relief layer. The layers stack into one height field; normals,
a top-left key light (Lambert + Blinn-Phong), a chrome environment term,
height-field cast shadows and ambient occlusion shade it per material, and
the result is box-filtered down to 1x with a dark outline round the alpha.
"""
import math
import numpy as np
from PIL import Image, ImageDraw

SS = 3                                    # supersampling factor
LIGHT = np.array([-0.52, -0.68, 0.52])    # towards the light: up and to the left
LIGHT = LIGHT / np.linalg.norm(LIGHT)
OUTLINE = (9, 5, 9)
# the studio: (direction towards the light, diffuse weight, highlight weight)
def _unit(v):
    v = np.array(v, dtype=np.float64); return v / np.linalg.norm(v)
LIGHTS = [(LIGHT, 1.0, 1.0),
          (_unit([-0.9, -0.05, 0.45]), 0.35, 0.55),   # a fill from the left
          (_unit([0.05, -0.9, 0.45]), 0.30, 0.50)]    # and one from above

# ------------------------------------------------------------------ filters
def _pad(a, k, wrap):
    wy, wx = wrap
    a = np.pad(a, ((k, k), (0, 0)), mode='wrap' if wy else 'edge')
    return np.pad(a, ((0, 0), (k, k)), mode='wrap' if wx else 'edge')

def box(a, k, wrap=(False, False)):
    if k <= 0:
        return a
    p = _pad(a, k, wrap)
    c = np.cumsum(p, axis=0)
    c = np.vstack([np.zeros((1, c.shape[1])), c])
    a1 = (c[2 * k + 1:] - c[:-2 * k - 1]) / (2 * k + 1)
    c = np.cumsum(a1, axis=1)
    c = np.hstack([np.zeros((c.shape[0], 1)), c])
    return (c[:, 2 * k + 1:] - c[:, :-2 * k - 1]) / (2 * k + 1)

def blur(a, r, wrap=(False, False)):
    """~gaussian of radius r (three box passes)."""
    k = max(1, int(round(r / 1.7)))
    for _ in range(3):
        a = box(a, k, wrap)
    return a

def shift(a, dx, dy, wrap=(False, False)):
    """a moved by (dx, dy) whole pixels; vacated pixels are 0 unless wrapped."""
    out = np.roll(a, (dy, dx), axis=(0, 1))
    if not wrap[0] and dy:
        if dy > 0: out[:dy] = 0
        else: out[dy:] = 0
    if not wrap[1] and dx:
        if dx > 0: out[:, :dx] = 0
        else: out[:, dx:] = 0
    return out

def dilate(m, r=1, wrap=(False, False)):
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r + r:
                out = np.maximum(out, shift(m, dx, dy, wrap))
    return out

def distance(inside, maxd, wrap=(False, False)):
    """approximate (octagonal) distance in pixels from each inside pixel to
    the nearest outside one, capped at maxd; alternating 4- and 8-neighbour
    erosions."""
    cur = inside.copy()
    d = np.zeros(inside.shape)
    for i in range(int(maxd)):
        if not cur.any():
            break
        d += cur
        e = cur & shift(cur, 1, 0, wrap) & shift(cur, -1, 0, wrap) & shift(cur, 0, 1, wrap) & shift(cur, 0, -1, wrap)
        if i % 2:
            e = e & shift(cur, 1, 1, wrap) & shift(cur, -1, -1, wrap) & shift(cur, 1, -1, wrap) & shift(cur, -1, 1, wrap)
        cur = e
    return d

# ------------------------------------------------------------------ canvas
class Canvas:
    """Masks drawn in 1x coordinates (floats welcome) at SS resolution."""
    def __init__(self, w, h, wrap=(False, False)):
        self.w, self.h, self.wrap = w, h, wrap
        self.W, self.H = w * SS, h * SS
        self.layers = []   # (mask, height_field, material, base)
        self.flat = 1.0    # higher: shallower-looking relief
        self.depth = 6.0   # relief height per unit, in 1x px
        self.inner = 0.55  # how dark the inner outlines are

    def mask(self):
        return Mask(self)

    def add(self, m, material, base=0.0, relief=1.0, profile='round', width=None, rough=0.0):
        """Put mask m on a layer at height `base` with a `profile` bulge of
        size `relief`: round (a tube or a pillow, rounded over `width` 1x px),
        flat (a plate with a bevelled rim), dome (a sphere-ish cap)."""
        a = m.a if isinstance(m, Mask) else m
        R = (width or 3.0) * SS / 2.0          # half-width of the rounding, SS px
        d = distance(a > 0.5, R + 2, self.wrap)
        d = blur(d, SS * 0.6, self.wrap) * (a > 0.5)
        t = np.clip(d / R, 0, 1)
        if profile == 'flat':                  # a plate with a rounded rim
            h = np.sin(t * math.pi / 2) ** 0.8
        elif profile == 'dome':                # a cap / a gem
            h = np.sqrt(1 - (1 - t) ** 2) ** 1.0 * (0.6 + 0.4 * t)
        else:                                  # a tube
            h = np.sqrt(1 - (1 - t) ** 2)
        h = h * relief
        if rough:
            rng = np.random.default_rng(len(self.layers) * 7919 + 13)
            n = blur(rng.standard_normal(a.shape), SS * 0.8, self.wrap)
            h = h + n * rough
        self.layers.append((a, h, material, base))

    def add_field(self, m, h, material, base=0.0):
        """Put mask m on a layer with a ready-made height field h (SS res)."""
        a = m.a if isinstance(m, Mask) else m
        self.layers.append((a, h * (a > 0.5), material, base))

    def grid(self):
        """1x coordinates of every SS pixel centre: (x, y) arrays."""
        ys, xs = np.mgrid[0:self.H, 0:self.W]
        return (xs + 0.5) / SS, (ys + 0.5) / SS

    def render(self, mats, shadow=True, outline=True, ao=0.55, shadow_len=7.0, drop=None):
        """drop=(dx, dy, softness, opacity, region): a soft shadow of the whole
        piece baked in (alpha below the shape threshold, so it only shows
        over other art), limited to region (a 1x bool array) when given."""
        W, H = self.W, self.H
        height = np.full((H, W), -1.0)
        alpha = np.zeros((H, W))
        mid = np.full((H, W), -1, dtype=int)
        for i, (a, h, mat, base) in enumerate(self.layers):
            z = base + h
            cover = a > 0.5
            take = cover                                  # later layers sit on top
            height = np.where(take, z, height)
            mid = np.where(take, i, mid)
            alpha = np.maximum(alpha, a)
        hz = np.where(height < 0, 0, height) * SS * self.depth      # relief in pixels
        gy, gx = np.gradient(hz)
        n = np.stack([-gx, -gy, np.full_like(gx, self.flat)], axis=-1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        ndl = np.clip(n @ LIGHT, 0, 1)
        half = LIGHT + np.array([0, 0, 1.0]); half /= np.linalg.norm(half)
        ndh = np.clip(n @ half, 0, 1)
        # reflection of the view ray (0,0,1): r = 2 nz n - v
        ry = 2 * n[..., 2] * n[..., 1]
        rx = 2 * n[..., 2] * n[..., 0]
        # cast shadows by marching the height field towards the light
        sh = np.ones((H, W))
        if shadow:
            step = SS
            lx, ly = LIGHT[0], LIGHT[1]
            norm = math.hypot(lx, ly)
            slope = LIGHT[2] / norm * 1.15
            steps = int(shadow_len * SS / step)
            occ = np.zeros((H, W))
            for k in range(1, steps + 1):
                # the height k steps towards the light (up-left of here)
                dx = int(round(lx / norm * k * step))
                dy = int(round(ly / norm * k * step))
                sample = shift(hz, -dx, -dy, self.wrap)
                occ = np.maximum(occ, np.clip((sample - hz - k * step * slope) / (SS * 2.0), 0, 1))
            sh = 1 - 0.78 * blur(occ, SS * 1.2, self.wrap)
        cav = blur(hz, SS * 5, self.wrap) - hz
        occl = np.clip(1 - ao * np.clip(cav / (SS * 6.0), 0, 1), 0.25, 1)
        rgb = np.zeros((H, W, 3))
        for i, (a, h, mat, base) in enumerate(self.layers):
            sel = mid == i
            if not sel.any():
                continue
            M = mats[mat] if isinstance(mat, str) else mat
            c = M.shade(ndl[sel], ndh[sel], rx[sel], ry[sel], n[sel], sh[sel], occl[sel], h[sel])
            rgb[sel] = c
        # inner outlines: the foot of every layer that sits on another one
        if self.inner > 0:
            foot = np.zeros((H, W), dtype=bool)
            for r in range(1, SS + 1):
                for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)):
                    nm = shift(mid.astype(float), dx, dy, self.wrap)
                    nh = shift(height, dx, dy, self.wrap)
                    foot |= (nm != mid) & (nm >= 0) & (nh > height + 0.05)
            rgb[foot] *= (1 - self.inner)
        rgb = np.clip(rgb, 0, 255)
        # down to 1x
        out = np.zeros((self.h, self.w, 4))
        A = alpha.reshape(self.h, SS, self.w, SS).mean(axis=(1, 3))
        C = (rgb * alpha[..., None]).reshape(self.h, SS, self.w, SS, 3).mean(axis=(1, 3))
        col = np.where(A[..., None] > 1e-6, C / np.maximum(A[..., None], 1e-6), 0)
        out[..., :3] = col
        out[..., 3] = A * 255
        if outline:
            inside = A >= 0.5
            ring = (dilate(inside.astype(float), 1, self.wrap) > 0) & ~inside
            out[ring, :3] = OUTLINE
            out[ring, 3] = 255
            # edge pixels inside get a touch of the outline too
            edge = inside & (dilate((~inside).astype(float), 1, self.wrap) > 0)
            out[edge, :3] = out[edge, :3] * 0.55 + np.array(OUTLINE) * 0.45
            out[edge, 3] = 255
            soft = (A > 0) & (A < 0.5) & ~ring
            out[soft, 3] = 0
        if drop:
            dx, dy, soft, op, region = drop
            A1 = out[..., 3] / 255.0
            sm = blur(shift(A1, dx, dy, self.wrap), soft, self.wrap) * op
            if region is not None:
                sm = sm * region
            under = A1 < 0.5
            sa = np.where(under, np.minimum(sm, 0.47), 0)
            out[..., :3] = np.where(under[..., None], 0, out[..., :3])
            out[..., 3] = np.where(under, sa * 255, out[..., 3])
        return np.clip(out, 0, 255).astype(np.uint8)

class Mask:
    """A drawable coverage mask at SS resolution; coordinates are 1x."""
    def __init__(self, cv):
        self.cv = cv
        self.im = Image.new('L', (cv.W, cv.H), 0)
        self.d = ImageDraw.Draw(self.im)
        self._a = None

    @property
    def a(self):
        if self._a is None:
            self._a = np.asarray(self.im, dtype=np.float64) / 255.0
        return self._a

    def _touch(self):
        self._a = None
        return self

    def _offsets(self):
        wy, wx = self.cv.wrap
        xs = [-self.cv.w, 0, self.cv.w] if wx else [0]
        ys = [-self.cv.h, 0, self.cv.h] if wy else [0]
        return [(x, y) for x in xs for y in ys]

    def poly(self, pts, fill=255):
        for ox, oy in self._offsets():
            self.d.polygon([((x + ox) * SS, (y + oy) * SS) for x, y in pts], fill=fill)
        return self._touch()

    def circle(self, cx, cy, r, fill=255):
        for ox, oy in self._offsets():
            x, y = (cx + ox) * SS, (cy + oy) * SS
            self.d.ellipse([x - r * SS, y - r * SS, x + r * SS, y + r * SS], fill=fill)
        return self._touch()

    def ring(self, cx, cy, r, w):
        self.circle(cx, cy, r + w / 2)
        return self.circle(cx, cy, r - w / 2, fill=0)

    def rect(self, x0, y0, x1, y1, fill=255):
        for ox, oy in self._offsets():
            self.d.rectangle([(x0 + ox) * SS, (y0 + oy) * SS, (x1 + ox) * SS - 1, (y1 + oy) * SS - 1], fill=fill)
        return self._touch()

    def stroke(self, pts, w0, w1=None, fill=255):
        """A polyline whose width tapers from w0 to w1, round-jointed."""
        w1 = w0 if w1 is None else w1
        n = len(pts)
        for i, (x, y) in enumerate(pts):
            t = i / max(1, n - 1)
            r = (w0 + (w1 - w0) * t) / 2
            if i:
                px, py = pts[i - 1]
                rp = (w0 + (w1 - w0) * (i - 1) / max(1, n - 1)) / 2
                dx, dy = x - px, y - py
                L = math.hypot(dx, dy) or 1
                nx, ny = -dy / L, dx / L
                self.poly([(px + nx * rp, py + ny * rp), (x + nx * r, y + ny * r),
                           (x - nx * r, y - ny * r), (px - nx * rp, py - ny * rp)], fill)
            self.circle(x, y, r, fill)
        return self._touch()

    def paste(self, other, op='max'):
        a = np.asarray(self.im, dtype=np.uint8)
        b = np.asarray(other.im, dtype=np.uint8)
        c = np.maximum(a, b) if op == 'max' else np.minimum(a, 255 - b) if op == 'sub' else np.minimum(a, b)
        self.im = Image.fromarray(c, 'L'); self.d = ImageDraw.Draw(self.im)
        return self._touch()

    def minus(self, other):
        return self.paste(other, 'sub')

    def clip_rect(self, x0, y0, x1, y1):
        keep = Image.new('L', self.im.size, 0)
        ImageDraw.Draw(keep).rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], fill=255)
        a = np.minimum(np.asarray(self.im), np.asarray(keep))
        self.im = Image.fromarray(a, 'L'); self.d = ImageDraw.Draw(self.im)
        return self._touch()

    def flip_x(self):
        self.im = self.im.transpose(Image.FLIP_LEFT_RIGHT); self.d = ImageDraw.Draw(self.im)
        return self._touch()

# ------------------------------------------------------------------ curves
def bezier(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append((u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
                    u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]))
    return out

def spiral(cx, cy, r0, r1, a0, turns, n=40):
    """points of a spiral from radius r0 at angle a0 (radians) winding in by
    `turns` (negative: the other way) to radius r1."""
    out = []
    for i in range(n + 1):
        t = i / n
        a = a0 + turns * 2 * math.pi * t
        r = r0 + (r1 - r0) * t
        out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out

# ------------------------------------------------------------------ materials
def lerp(a, b, t):
    a = np.asarray(a, dtype=np.float64); b = np.asarray(b, dtype=np.float64)
    t = np.asarray(t)[..., None]
    return a + (b - a) * t

class Metal:
    """Gunmetal / pewter / chrome: a tone ramp lit by Lambert, a Blinn-Phong
    highlight and a horizon-banded environment reflection."""
    def __init__(self, dark, mid, light, spec=1.0, shin=38, env=0.35, amb=0.22, tint=(255, 255, 255)):
        self.dark, self.mid, self.light = dark, mid, light
        self.spec, self.shin, self.env, self.amb = spec, shin, env, amb
        self.tint = np.array(tint, dtype=np.float64)

    def shade(self, ndl, ndh, rx, ry, n, sh, occ, h):
        V = np.array([0, 0, 1.0])
        dif = np.zeros(ndl.shape); spc = np.zeros(ndl.shape)
        for k, (L, wd, ws) in enumerate(LIGHTS):
            s_ = sh if k == 0 else np.clip(0.5 + 0.5 * sh, 0, 1)
            dif += wd * np.clip(n @ L, 0, 1) * s_
            hv = _unit(L + V)
            spc += ws * np.clip(n @ hv, 0, 1) ** self.shin * s_
        lit = np.clip((self.amb + (1 - self.amb) * dif / 1.25) * occ, 0, 1.2)
        base = np.where((lit < 0.5)[..., None], lerp(self.dark, self.mid, lit * 2),
                        lerp(self.mid, self.light, np.clip(lit * 2 - 1, 0, 1)))
        # environment: a bright sky above the horizon, a dark band just under
        # it, a dim ground: what makes it read as polished metal
        env = np.where(ry < -0.2, 0.85 + 0.15 * np.clip(-ry, 0, 1),
               np.where(ry < 0.1, 0.04, 0.30 + 0.12 * np.clip(-rx, -1, 1)))
        c = base * (1 - self.env) + (env * occ * np.clip(sh, 0.35, 1))[..., None] * self.env * self.tint
        return c + (spc * self.spec * 255)[..., None]

class Gem:
    """Faceted-looking red glass: a deep body that glows on the side away
    from the light, a sharp white highlight."""
    def __init__(self, deep=(60, 0, 8), body=(170, 10, 24), glow=(255, 70, 70), spec=1.4, shin=60):
        self.deep, self.body, self.glow, self.spec, self.shin = deep, body, glow, spec, shin

    def shade(self, ndl, ndh, rx, ry, n, sh, occ, h):
        back = np.clip(-(n[..., 0] * LIGHT[0] + n[..., 1] * LIGHT[1]) * 1.3, 0, 1)  # far side
        c = lerp(self.deep, self.body, np.clip(0.25 + 0.75 * ndl, 0, 1) * occ)
        c = c + lerp((0, 0, 0), self.glow, back * 0.55 * np.clip(h * 1.5, 0, 1))
        c = c + (ndh ** self.shin * self.spec * 255)[..., None]
        return c

class Matte:
    """Plain lit surface (petals, lacquer, leather)."""
    def __init__(self, dark, light, spec=0.15, shin=12, amb=0.25):
        self.dark, self.light, self.spec, self.shin, self.amb = dark, light, spec, shin, amb

    def shade(self, ndl, ndh, rx, ry, n, sh, occ, h):
        lit = np.clip((self.amb + (1 - self.amb) * ndl) * sh * occ, 0, 1)
        return lerp(self.dark, self.light, lit) + (ndh ** self.shin * self.spec * 255 * sh)[..., None]

def save(arr, path):
    Image.fromarray(arr, 'RGBA').save(path, optimize=True)
