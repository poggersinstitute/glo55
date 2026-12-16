#!/usr/bin/env python3
# Riso art: lofi, hand-inked retro windows for Glo55. Run from the theme
# directory:  python3 make-art.py   (needs numpy and Pillow; writes art/).
#
# Everything is drawn here from numbers: thick navy ink outlines that wobble
# a little (as if inked by hand), flat pastel fills, risograph grain, halftone
# dots in the cel shading and a solid offset print shadow. The frame is cut
# into tiles (they repeat along the edges, so the wobble is periodic) and
# corner pieces; the shaped window takes its outline from their alpha.
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

SS = 4                       # supersampling for anti-aliasing
P = 192                      # period of the frame's edge tiles
C = 16                       # corner piece width
SH = 5                       # offset print shadow
L, T, R, B = 11, 38, 11 + SH, 11 + SH   # window insets
OL = 4                       # outer ink

INK, INK_SOFT = '#1f2142', '#67648a'
BEIGE, BEIGE_D, BEIGE_L = '#d8cfbf', '#b9ad99', '#f1ebdf'
PALE, PALE_D, PALE_L = '#e7e2d9', '#d3ccc0', '#f5f2ec'
MINT, MINT_D, MINT_L = '#9fd9c4', '#6db7a2', '#cdeee1'
LAV, LAV_D, LAV_L = '#b8a8dc', '#8f7cc4', '#d4c9ee'
SHADOW, SHADOW_SOFT = '#4c3f7c', '#8b7fb6'
BRICK, BRICK_SOFT = '#b4473e', '#b58d88'
MUSTARD, MUSTARD_D = '#e8b84a', '#c08f2c'
PEACH = '#f2b6a0'
YELLOW = '#f6cf4b'
BARS = {   # the toolbar's two reds: base, shade, light, chip, chip-hover, plate
    'carmine': dict(base='#b02a3e', shade='#86192d', light='#cf5662', chip='#7e1a2c', hover='#c23d4e', plate='#6a1424'),
    'ocher':   dict(base='#b3532f', shade='#8a3a1e', light='#d27a4f', chip='#82361b', hover='#c4643a', plate='#6c2b14'),
}

def rgb(h): h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)

# ------------------------------------------------------------ the canvas
class Canvas:
    """An SS-times supersampled RGBA canvas painted with boolean masks."""
    def __init__(s, w, h):
        s.w, s.h = w, h
        ys, xs = np.mgrid[0:h * SS, 0:w * SS]
        s.X, s.Y = (xs + 0.5) / SS, (ys + 0.5) / SS
        s.rgb = np.zeros((h * SS, w * SS, 3)); s.a = np.zeros((h * SS, w * SS))
        s.grain = np.zeros((h * SS, w * SS))
    def paint(s, m, col, grain=1.0):
        s.rgb[m] = rgb(col); s.a[m] = 1; s.grain[m] = grain
    def out(s, hard=True, seed=1, amount=7.0):
        f = lambda v: v.reshape(s.h, SS, s.w, SS, *v.shape[2:]).mean(axis=(1, 3))
        a = f(s.a); pm = f(s.rgb * s.a[..., None]); g = f(s.grain * s.a) / np.maximum(a, 1e-6)
        col = pm / np.maximum(a, 1e-6)[..., None]
        rng = np.random.default_rng(seed)
        n = rng.normal(0, 1, (s.h, s.w))
        speck = (rng.random((s.h, s.w)) < 0.012) * rng.choice([-1, 1], (s.h, s.w)) * 2.2
        col = col + ((n + speck) * amount * g)[..., None]
        al = (a >= 0.5) * 255.0 if hard else a * 255
        im = np.dstack([np.clip(col, 0, 255), al]).round().astype(np.uint8)
        return Image.fromarray(im, 'RGBA')

def sd_rrect(X, Y, x0, y0, x1, y1, r):
    """Signed distance to a rounded rectangle (negative inside)."""
    cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
    qx, qy = np.abs(X - cx) - (hx - r), np.abs(Y - cy) - (hy - r)
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

def wob(u, period, seed):
    """A smooth wobble in [-1, 1], periodic in `period`."""
    rnd = random.Random(seed); v = 0; tot = 0
    for k, amp in ((1, 1.0), (2, 0.7), (3, 0.5), (5, 0.35), (8, 0.25)):
        ph = rnd.random() * 2 * math.pi; v = v + amp * np.sin(2 * math.pi * k * u / period + ph); tot += amp
    return v / tot

def halftone(X, Y, density, pitch=4.0):
    """Round halftone dots on a square grid; density 0..1 gives the dot area."""
    dx, dy = (X % pitch) - pitch / 2, (Y % pitch) - pitch / 2
    rad = np.sqrt(np.clip(density, 0, 1) * pitch * pitch / math.pi)
    return dx * dx + dy * dy < rad * rad

# ------------------------------------------------------------ the frame
FRAME = {
    'focused':   dict(ink=INK, fill=BEIGE, shade=BEIGE_D, light=BEIGE_L, shadow=SHADOW, dots=1.0),
    'unfocused': dict(ink=INK_SOFT, fill=PALE, shade=PALE_D, light=PALE_L, shadow=SHADOW_SOFT, dots=0.45),
}

def frame(st, W, H):
    """The whole frame at W x H, its wobble anchored so the tiles repeat."""
    p = FRAME[st]; c = Canvas(W, H); X, Y = c.X, c.Y
    bw, bh = W - SH, H - SH                                   # the window body
    # where along its edge each point is (top/bottom from x = C, sides from y = T)
    ux, uy = (X - C) % P, (Y - T) % P
    body = sd_rrect(X, Y, 0, 0, bw, bh, 5) < 0
    shadow = (sd_rrect(X, Y, SH, SH, bw + SH, bh + SH, 5) < 0) & ~body
    sh_dots = halftone(X + 1, Y + 1, 0.22 * p['dots'])
    c.paint(shadow, p['shadow'], 0.6)
    c.paint(shadow & sh_dots, INK if st == 'focused' else SHADOW, 0.3)
    c.paint(body, p['fill'])
    # outer ink: its inner edge wobbles (the silhouette stays clean)
    d = -sd_rrect(X, Y, 0, 0, bw, bh, 5)
    near_side = np.minimum(X, bw - X) < np.minimum(Y, bh - Y)
    t = OL + np.where(near_side, 0.9 * wob(uy, P, 11), 0.9 * wob(ux, P, 12))
    corner = np.hypot(np.minimum(X, bw - X), np.minimum(Y, bh - Y)) < 7
    t = t + corner * 0.9                                      # pen pressure at the corners
    # the title bar: a light dash under the ink, cel shade with halftone at the foot
    tb = body & (Y < T - 3)
    dash = (Y > OL + 1.2) & (Y < OL + 2.8) & (((X - C) % 48) < 30) & (X > 10) & (X < bw - 8)
    c.paint(tb & dash, p['light'])
    foot = tb & (Y > T - 10)
    dens = np.clip((Y - (T - 11)) / 8, 0, 1) * 0.55 * p['dots']
    c.paint(foot & halftone(X, Y, dens), p['shade'], 0.6)
    c.paint(tb & (Y > T - 5), p['shade'], 0.6)
    # the client's surround: beige border (light on the left, cel shade right
    # and bottom), then an inner ink line round the client
    cl = (X >= L) & (X < W - R) & (Y >= T) & (Y < H - B)
    border = body & ~tb & ~cl
    c.paint(border & (X > bw - OL - 3.2), p['shade'], 0.6)
    c.paint(border & (Y > bh - OL - 3.2) & (X > OL + 2), p['shade'], 0.6)
    c.paint(border & (X < OL + 2.0) & (Y > T - 1), p['light'])
    inner = (X >= L - 2 - 0.4 * wob(uy, P, 21)) & (X < W - R + 2 + 0.4 * wob(uy, P, 22)) & \
            (Y >= T - 3 - 0.5 * wob(ux, P, 23)) & (Y < H - B + 2 + 0.4 * wob(ux, P, 24)) & ~cl
    c.paint(inner & body, p['ink'], 0.15)
    c.paint(body & (d < t), p['ink'], 0.15)
    # a pen restart where each corner piece meets its edge: a short blob of ink
    for x in (C, W - C):
        for y0, y1 in ((0, OL + 1.2), (bh - OL - 1.2, bh)):
            c.paint(body & (np.abs(X - x) < 2.2) & (Y >= y0) & (Y < y1), p['ink'], 0.15)
    c.paint(cl, '#000000'); c.a[cl] = 0                       # the client is not the frame's
    return c.out(seed=7 if st == 'focused' else 8)

def cut_frame(st):
    W0, H0 = 2 * C + P, T + B + P
    im = frame(st, W0, H0); d = f'art/{st}'
    pieces = {
        'top': (C, 0, C + P, T), 'bottom': (C, H0 - B, C + P, H0),
        'left': (0, T, L, T + P), 'right': (W0 - R, T, W0, T + P),
        'corner-tl': (0, 0, C, T), 'corner-tr': (W0 - C, 0, W0, T),
        'corner-bl': (0, H0 - B, C, H0), 'corner-br': (W0 - C, H0 - B, W0, H0),
    }
    for n, box in pieces.items():
        im.crop(box).save(f'{d}/{n}.png')
    return im

# ------------------------------------------------------------ inked shapes (Pillow)
def wobbly_rrect(x0, y0, x1, y1, r, amp, seed, n=56):
    """Points round a rounded rectangle, nudged a little off true."""
    rnd = random.Random(seed); pts = []
    corners = [(x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)]
    for cx, cy, a0 in corners:
        for i in range(n // 4):
            a = math.radians(a0 + 90 * i / (n // 4 - 1))
            j = amp * (rnd.random() - 0.5) * 2
            pts.append(((cx + (r + j) * math.cos(a)) * SS, (cy + (r + j) * math.sin(a)) * SS))
    return pts

def big(w, h): return Image.new('RGBA', (w * SS, h * SS), (0, 0, 0, 0))
def down(im): return im.resize((im.width // SS, im.height // SS), Image.LANCZOS)
def col(h, a=255): return tuple(int(x) for x in rgb(h)) + (a,)

def grainify(im, seed, amount=6.0):
    a = np.asarray(im).astype(float); rng = np.random.default_rng(seed)
    a[..., :3] += rng.normal(0, amount, a.shape[:2])[..., None]
    return Image.fromarray(np.clip(a, 0, 255).round().astype(np.uint8), 'RGBA')

def inked(w, h, x0, y0, x1, y1, r, fill, ink, seed, ol=2.0, shadow=None, sh=2, amp=0.35):
    """An ink-outlined rounded box with an optional offset print shadow."""
    im = big(w, h); d = ImageDraw.Draw(im)
    if shadow:
        d.polygon(wobbly_rrect(x0 + sh, y0 + sh, x1 + sh, y1 + sh, r, amp, seed + 5), fill=col(shadow))
    d.polygon(wobbly_rrect(x0, y0, x1, y1, r, amp, seed), fill=col(ink))
    d.polygon(wobbly_rrect(x0 + ol, y0 + ol, x1 - ol, y1 - ol, max(1, r - ol), amp * 0.8, seed + 1), fill=col(fill))
    return im, d

def icon(st, n=20):
    """The app icon: two overlapping rings in an inked rounded square."""
    f = st == 'focused'; ink = INK if f else INK_SOFT
    im, d = inked(n, n, 0.5, 0.5, n - 1.5, n - 1.5, 4, MINT if f else PALE_D, ink, 31, shadow=None)
    for cx, cy, rr_, fill in ((7.3, 8.0, 4.4, PEACH if f else PALE_L), (12.2, 11.4, 4.4, LAV if f else PALE)):
        d.ellipse([(cx - rr_) * SS, (cy - rr_) * SS, (cx + rr_) * SS, (cy + rr_) * SS], fill=col(ink))
        k = rr_ - 1.6
        d.ellipse([(cx - k) * SS, (cy - k) * SS, (cx + k) * SS, (cy + k) * SS], fill=col(fill))
    d.ellipse([5.2 * SS, 5.6 * SS, 7.0 * SS, 7.4 * SS], fill=col('#ffffff', 220 if f else 120))
    return down(im)

BW, BH = 22, 20
def button(kind, st, mode):
    """Square inked buttons: collapse _, fullscreen box, close X (brick red)."""
    f = st == 'focused'; ink = INK if f else INK_SOFT
    face = {'idle': BEIGE_L if f else PALE_L, 'hover': MINT, 'pressed': MINT_D}[mode]
    off = 2 if mode == 'pressed' else 0
    im = big(BW, BH); d = ImageDraw.Draw(im)
    if mode != 'pressed':
        d.polygon(wobbly_rrect(2, 2, BW, BH, 3, 0.3, 41), fill=col(SHADOW if f else SHADOW_SOFT))
    d.polygon(wobbly_rrect(off, off, BW - 2 + off, BH - 2 + off, 3, 0.3, 42), fill=col(ink))
    d.polygon(wobbly_rrect(off + 2, off + 2, BW - 4 + off, BH - 4 + off, 2, 0.25, 43), fill=col(face))
    if mode == 'idle':   # a cel shade along the foot of the face
        d.rectangle([(off + 3) * SS, (BH - 7 + off) * SS, (BW - 5 + off) * SS, (BH - 4.6 + off) * SS],
                    fill=col(BEIGE if f else PALE))
    cx, cy = (BW - 2) / 2 + off, (BH - 2) / 2 + off
    g = col(ink); w = 2.6 * SS
    if kind == 'collapse':
        d.rounded_rectangle([(cx - 5) * SS, (cy + 2) * SS, (cx + 5) * SS, (cy + 4.6) * SS], radius=SS, fill=g)
    elif kind == 'fullscreen':
        d.rounded_rectangle([(cx - 5.5) * SS, (cy - 4.5) * SS, (cx + 5.5) * SS, (cy + 4.5) * SS], radius=SS, fill=g)
        d.rectangle([(cx - 3.2) * SS, (cy - 1.4) * SS, (cx + 3.2) * SS, (cy + 2.3) * SS], fill=col(face))
    else:
        x = col(BRICK if f else BRICK_SOFT) if mode != 'pressed' else col('#ffffff')
        for a, b in (((-4.5, -4.5), (4.5, 4.5)), ((-4.5, 4.5), (4.5, -4.5))):
            d.line([(cx + a[0]) * SS, (cy + a[1]) * SS, (cx + b[0]) * SS, (cy + b[1]) * SS], fill=g, width=int(w + 2 * SS))
        for a, b in (((-4.5, -4.5), (4.5, 4.5)), ((-4.5, 4.5), (4.5, -4.5))):
            d.line([(cx + a[0]) * SS, (cy + a[1]) * SS, (cx + b[0]) * SS, (cy + b[1]) * SS], fill=x, width=int(w))
    out = down(im); a = np.asarray(out).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)            # hard edges: the frame is shaped
    return Image.fromarray(a, 'RGBA')

# ------------------------------------------------------------ the toolbar
TBH, TBP = 40, 256           # bar height (32 red, 3 ink, 5 shadow), tile period

def strip(bar):
    b = BARS[bar]; c = Canvas(TBP, TBH); X, Y = c.X, c.Y
    red_end = 32 + 0.6 * wob(X, TBP, 51)
    c.paint(Y < TBH, SHADOW, 0.6)
    c.paint(halftone(X + 1, Y, 0.2), INK, 0.3)
    c.paint(Y < red_end + 3, INK, 0.15)
    c.paint(Y < red_end, b['base'])
    dens = np.clip((Y - 18) / 14, 0, 1) * 0.6
    c.paint((Y < red_end) & halftone(X, Y, dens), b['shade'], 0.7)
    c.paint((Y > 2.2) & (Y < 3.8) & ((X % 64) < 38), b['light'])
    c.paint((Y > 2.2) & (Y < 3.8) & ((X % 64) > 42) & ((X % 64) < 46), b['light'])
    return c.out(hard=False, seed=5, amount=8)

def chip(bar, mode, w=44, h=24):
    """A workspace chip: inked, with an offset shadow; the face drops on press."""
    b = BARS[bar]
    face = {'idle': b['chip'], 'hover': b['hover'], 'active': MUSTARD, 'pressed': MUSTARD_D}[mode]
    off = 2 if mode == 'pressed' else 0
    im = big(w, h); d = ImageDraw.Draw(im)
    if mode != 'pressed':
        d.polygon(wobbly_rrect(2, 2, w, h, 6, 0.0, 61), fill=col(INK, 150 if mode != 'active' else 255))
    d.polygon(wobbly_rrect(off, off, w - 2 + off, h - 2 + off, 6, 0.0, 62), fill=col(INK))
    d.polygon(wobbly_rrect(off + 2, off + 2, w - 4 + off, h - 4 + off, 4.5, 0.0, 63), fill=col(face))
    if mode == 'active':
        d.rectangle([(off + 6) * SS, (off + 4) * SS, (w - 8 + off) * SS, (off + 5.4) * SS], fill=col('#fbe7a6'))
    return down(im)

def plate(bar, w=168, h=26):
    b = BARS[bar]
    im = big(w, h); d = ImageDraw.Draw(im)
    d.polygon(wobbly_rrect(2, 2, w, h, 7, 0.0, 71), fill=col(INK, 150))
    d.polygon(wobbly_rrect(0, 0, w - 2, h - 2, 7, 0.0, 72), fill=col(INK))
    d.polygon(wobbly_rrect(2, 2, w - 4, h - 4, 5.5, 0.0, 73), fill=col(b['plate']))
    # a mint sparkle and a little dial, drawn into the plate's left cap
    cx, cy = 13, 11.5
    for a in range(4):
        ang = math.pi / 2 * a
        pts = [(cx + 6 * math.cos(ang), cy + 6 * math.sin(ang)), (cx + 1.3 * math.cos(ang + math.pi / 4) * 1.4, cy + 1.3 * math.sin(ang + math.pi / 4) * 1.4),
               (cx, cy), (cx + 1.3 * math.cos(ang - math.pi / 4) * 1.4, cy + 1.3 * math.sin(ang - math.pi / 4) * 1.4)]
        d.polygon([(x * SS, y * SS) for x, y in pts], fill=col(MINT))
    return down(im)

def dot():
    im = big(8, 8); d = ImageDraw.Draw(im)
    d.ellipse([0.5 * SS, 0.5 * SS, 7.5 * SS, 7.5 * SS], fill=col(INK))
    d.ellipse([2 * SS, 2 * SS, 6 * SS, 6 * SS], fill=col(MINT))
    return down(im)

def logo(n=28):
    """The toolbar's mark: the app icon on a beige tile with a print shadow."""
    im, d = inked(n, n, 0, 0, n - 3, n - 3, 6, BEIGE_L, INK, 81, shadow=INK, sh=2.5)
    ic = icon('focused', 20).resize((20 * SS, 20 * SS), Image.LANCZOS)
    im.alpha_composite(ic, (int(2.5 * SS), int(2.5 * SS)))
    return down(im)

# ------------------------------------------------------------ the wallpaper
def wallpaper(n=512, cell=32):
    """A lavender grid with grain and a scatter of inked doodles (it tiles)."""
    a = np.empty((n, n, 3)); a[:] = rgb(LAV)
    ys, xs = np.mgrid[0:n, 0:n]
    a[(xs % cell == 0) | (ys % cell == 0)] = rgb('#c6b9e7')
    a[(xs % (cell * 4) == 0) | (ys % (cell * 4) == 0)] = rgb('#cdc2ec')
    rng = np.random.default_rng(3)
    a += rng.normal(0, 5.5, (n, n))[..., None]
    a += ((rng.random((n, n)) < 0.01) * rng.choice([-1, 1], (n, n)) * 14)[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert('RGBA')
    lay = big(n, n); d = ImageDraw.Draw(lay); rnd = random.Random(9)
    def sparkle(cx, cy, s, fill):
        for k, (ink_, s2) in enumerate(((INK, s + 1.6), (fill, s))):
            pts = []
            for i in range(8):
                ang = math.pi / 4 * i - math.pi / 2; rr_ = s2 if i % 2 == 0 else s2 * 0.32
                pts.append(((cx + rr_ * math.cos(ang)) * SS, (cy + rr_ * math.sin(ang)) * SS))
            d.polygon(pts, fill=col(ink_))
    def ring(cx, cy, r, fill):
        d.ellipse([(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS], fill=col(INK))
        k = r - 1.8
        d.ellipse([(cx - k) * SS, (cy - k) * SS, (cx + k) * SS, (cy + k) * SS], fill=col(fill))
    def plus(cx, cy, s):
        d.line([(cx - s) * SS, cy * SS, (cx + s) * SS, cy * SS], fill=col(LAV_D), width=int(2 * SS))
        d.line([cx * SS, (cy - s) * SS, cx * SS, (cy + s) * SS], fill=col(LAV_D), width=int(2 * SS))
    spots = [(60, 76), (290, 96), (430, 150), (150, 230), (360, 300), (40, 380), (240, 430), (470, 440), (120, 480), (330, 180)]
    for i, (x, y) in enumerate(spots):
        k = i % 5
        if k == 0: sparkle(x, y, 9, '#ffffff')
        elif k == 1: ring(x, y, 5.5, MINT)
        elif k == 2: sparkle(x, y, 6, MUSTARD)
        elif k == 3: plus(x, y, 5)
        else: ring(x, y, 4, PEACH)
    im.alpha_composite(down(lay))
    return im.convert('RGB')

if __name__ == '__main__':
    for st in ('focused', 'unfocused'):
        os.makedirs(f'art/{st}', exist_ok=True)
        cut_frame(st)
        icon(st).save(f'art/{st}/icon.png')
        for k in ('collapse', 'fullscreen', 'close'):
            button(k, st, 'idle').save(f'art/{st}/btn-{k}.png')
            if st == 'focused':
                button(k, st, 'hover').save(f'art/btn-{k}-hover.png')
                button(k, st, 'pressed').save(f'art/btn-{k}-pressed.png')
    for bar in BARS:
        os.makedirs(f'art/{bar}', exist_ok=True)
        strip(bar).save(f'art/{bar}/strip.png')
        plate(bar).save(f'art/{bar}/plate.png')
        for m in ('idle', 'hover', 'active', 'pressed'):
            chip(bar, m).save(f'art/{bar}/ws-{m}.png')
    dot().save('art/ws-dot.png')
    logo().save('art/logo.png')
    wallpaper().save('art/desktop.png', optimize=True)
    print('art written')
