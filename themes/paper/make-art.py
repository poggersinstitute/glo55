#!/usr/bin/env python3
# ---- artkit: tiny helpers shared by the theme art scripts (Pillow only) ----
import math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 4  # supersampling factor for anti-aliased shapes

def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def lerp(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(len(c1)))

def vgrad(w, h, stops):
    """Vertical gradient; stops = [(t, '#rrggbb'), ...] with t in 0..1."""
    im = Image.new('RGBA', (w, h))
    px = im.load()
    st = [(t, hexc(c) if isinstance(c, str) else c) for t, c in stops]
    for y in range(h):
        t = y / max(1, h - 1)
        for i in range(len(st) - 1):
            if st[i][0] <= t <= st[i + 1][0]:
                a, b = st[i], st[i + 1]
                u = (t - a[0]) / max(1e-9, b[0] - a[0])
                c = lerp(a[1], b[1], u)
                break
        else:
            c = st[-1][1]
        for x in range(w):
            px[x, y] = c
    return im

def big(w, h, fill=(0, 0, 0, 0)):
    return Image.new('RGBA', (w * S, h * S), fill)

def down(im):
    w, h = im.size
    return im.convert('RGBa').resize((w // S, h // S), Image.LANCZOS).convert('RGBA')

def harden(im, thr=128):
    """1-bit alpha (X SHAPE is 1-bit): kept pixels become opaque, the rest clear."""
    im = im.copy()
    px = im.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= thr else (0, 0, 0, 0)
    return im

def mask_rrect(w, h, r, corners=(True, True, True, True)):
    """Hard-edged rounded-rect mask (L) at 1x; corners = tl, tr, br, bl."""
    m = big(w, h).convert('L')
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w * S - 1, h * S - 1], r * S, fill=255, corners=corners)
    m = m.resize((w, h), Image.LANCZOS)
    return m.point(lambda v: 255 if v >= 128 else 0)

def apply_mask(im, m):
    im = im.copy()
    a = im.getchannel('A')
    from PIL import ImageChops
    im.putalpha(ImageChops.multiply(a, m))
    return im

def rr(d, box, r, **kw):
    x0, y0, x1, y1 = box
    d.rounded_rectangle([x0 * S, y0 * S, x1 * S - 1, y1 * S - 1], r * S, **kw)

def ell(d, box, **kw):
    x0, y0, x1, y1 = box
    d.ellipse([x0 * S, y0 * S, x1 * S - 1, y1 * S - 1], **kw)

def line(d, pts, width, fill):
    d.line([(x * S, y * S) for x, y in pts], fill=fill, width=int(width * S), joint='curve')

def over(dst, src, xy=(0, 0)):
    dst.alpha_composite(src, xy)
    return dst

def grad_in_mask(w, h, stops, m):
    g = vgrad(w, h, stops)
    g.putalpha(m)
    return g
# ---- end artkit ----
# Paper art: just the wallpaper (the frames and toolbar are solid and text
# elements). Run from the theme directory:  python3 make-art.py
# A sheet of warm paper with fibre grain, a margin rule and a small colophon.
import os
os.makedirs('art', exist_ok=True)
W, H = 1920, 1200
rnd = random.Random(8)
paper = Image.new('RGBA', (W, H), hexc('#f4f1ea'))
# fibres: short faint strokes in two tones
fib = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(fib)
for _ in range(9000):
    x, y = rnd.uniform(0, W), rnd.uniform(0, H)
    a = rnd.uniform(0, math.pi); l = rnd.uniform(3, 14)
    c = (120, 110, 95, rnd.randint(10, 28)) if rnd.random() < 0.7 else (255, 255, 255, rnd.randint(30, 60))
    d.line([(x, y), (x + l * math.cos(a), y + l * math.sin(a))], fill=c, width=1)
paper.alpha_composite(fib)
noise = Image.effect_noise((W, H), 30).convert('L').point(lambda v: int(abs(v - 128) * 0.12))
gr = Image.new('RGBA', (W, H), (90, 80, 60, 255)); gr.putalpha(noise)
paper.alpha_composite(gr)
d = ImageDraw.Draw(paper)
d.line([(150, 0), (150, H)], fill=hexc('#d9a7a0'), width=2)         # margin rule
for y in range(140, H, 44):                                           # faint ruled lines
    d.line([(0, y), (W, y)], fill=hexc('#cfd8dc', 110), width=1)
try:
    f1 = ImageFont.truetype('fonts/IBMPlexSerif-Italic.ttf', 30)
    f2 = ImageFont.truetype('fonts/IBMPlexMono-Regular.ttf', 16)
    d.text((W - 600, H - 150), 'glo55, on paper.', font=f1, fill=hexc('#1a1a1a'))
    d.text((W - 600, H - 104), 'set in IBM Plex Serif & Mono', font=f2, fill=hexc('#6b6b6b'))
except OSError:
    pass
paper.convert('RGB').save('art/desktop.jpg', quality=88)
print('paper art written')
