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
# Sekai Pop art: pastel sticker chrome for Glo55. Run from the theme
# directory:  python3 make-art.py   (writes art/). Rounded frames are hard
# 1-bit SHAPE cuts; toolbar chips are anti-aliased (alpha-blended onto the bar).
import os
os.makedirs('art/focused', exist_ok=True)
os.makedirs('art/unfocused', exist_ok=True)
PLUM, INK2, PINK, PINK_L, MINT, SKY, ICE, WHITE = '#4a3a5c', '#9cb5c8', '#f5a3c7', '#fbd3e5', '#a8e6cf', '#adcfdd', '#e5ecf0', '#ffffff'
FW, FH, TOP, R, OL = 48, 56, 32, 12, 3

PAL = {
    'focused':   dict(ol=PLUM, bar=PINK_L, body=WHITE, heart=PINK, heart_ol=PLUM),
    'unfocused': dict(ol=INK2, bar=ICE, body=WHITE, heart=ICE, heart_ol=INK2),
}

def frame(p, rolled=False):
    h = TOP if rolled else FH
    im = big(FW, h); d = ImageDraw.Draw(im)
    rr(d, (0, 0, FW, h), R, fill=hexc(p['ol']))
    rr(d, (OL, OL, FW - OL, h - OL), R - OL, fill=hexc(p['body']))
    # the title band: clip a rectangle to the inner rounded shape
    band = big(FW, h); db = ImageDraw.Draw(band)
    db.rectangle([0, 0, FW * S, ((h - OL) if rolled else (TOP - 2)) * S], fill=hexc(p['bar']))
    m = big(FW, h).convert('L'); rr(ImageDraw.Draw(m), (OL, OL, FW - OL, h - OL), R - OL, fill=255)
    band.putalpha(ImageChops.multiply(band.getchannel('A'), m))
    im.alpha_composite(band)
    if not rolled:
        d.rectangle([OL * S, (TOP - 2) * S, (FW - OL) * S, TOP * S - 1], fill=hexc(p['ol']))   # rule under the band
    return harden(down(im))

HEART = ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
def heart(p, scale=1):
    w, h = len(HEART[0]) + 2, len(HEART) + 2
    im = Image.new('RGBA', (w, h))
    px = im.load()
    for y, row in enumerate(HEART):
        for x, c in enumerate(row):
            if c == '1':
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    xx, yy = x + 1 + dx, y + 1 + dy
                    if px[xx, yy][3] == 0:
                        px[xx, yy] = hexc(p['heart_ol'])
    for y, row in enumerate(HEART):
        for x, c in enumerate(row):
            if c == '1':
                px[x + 1, y + 1] = hexc(p['heart'])
    px[2, 2] = hexc(WHITE)
    return im.resize((w * scale, h * scale), Image.NEAREST)

CHIP = {'collapse': MINT, 'fullscreen': SKY, 'close': PINK}
def chip(kind, col, state):
    n = 18
    p = PAL[col]
    fill = hexc(CHIP[kind]) if col == 'focused' else hexc(ICE)
    ol = hexc(p['ol']); g = hexc(PLUM if col == 'focused' else INK2)
    if state == 'hover':
        fill = lerp(fill, hexc(WHITE), 0.35)
    if state == 'pressed':
        fill, g = hexc(PLUM), hexc(WHITE)
    im = big(n, n); d = ImageDraw.Draw(im)
    ell(d, (0, 0, n, n), fill=ol)
    ell(d, (2, 2, n - 2, n - 2), fill=fill)
    ell(d, (4.5, 3.5, 8.5, 6.5), fill=hexc(WHITE, 200 if state != 'pressed' else 60))   # sticker shine
    if kind == 'collapse':
        line(d, [(5.5, 10), (12.5, 10)], 2, g)
    elif kind == 'fullscreen':
        d.rounded_rectangle([5.6 * S, 5.6 * S, 12.4 * S, 12.4 * S], 1.5 * S, outline=g, width=int(1.8 * S))
    else:
        line(d, [(6, 6), (12, 12)], 2, g); line(d, [(12, 6), (6, 12)], 2, g)
    return down(im)

from PIL import ImageChops
for col, p in PAL.items():
    frame(p).save(f'art/{col}/frame.png')
    frame(p, rolled=True).save(f'art/{col}/bar.png')
    heart(p).save(f'art/{col}/heart.png')
    for k in CHIP:
        chip(k, col, 'idle').save(f'art/{col}/btn-{k}.png')
for k in CHIP:
    chip(k, 'focused', 'hover').save(f'art/btn-{k}-hover.png')
    chip(k, 'focused', 'pressed').save(f'art/btn-{k}-pressed.png')

# ---- toolbar: a pastel bottom bar with a plum top edge and chips ----
BAR_H = 36
strip = Image.new('RGBA', (8, BAR_H), hexc(PINK_L))
d = ImageDraw.Draw(strip)
d.rectangle([0, 0, 7, 2], fill=hexc(PLUM))
d.line([(0, 3), (7, 3)], fill=hexc(WHITE))
strip.save('art/strip.png')
def pchip(w, h, fill, ol=PLUM, olw=2, shine=True):
    im = big(w, h); d = ImageDraw.Draw(im)
    rr(d, (0, 0, w, h), h / 2, fill=hexc(ol))
    rr(d, (olw, olw, w - olw, h - olw), h / 2 - olw, fill=hexc(fill))
    if shine:
        rr(d, (h / 2 - 2, olw + 2, h / 2 + 6, olw + 5), 1.5, fill=hexc(WHITE, 190))
    return down(im)
pchip(48, 24, WHITE).save('art/ws-idle.png')
pchip(48, 24, '#fff4f9').save('art/ws-hover.png')
pchip(48, 24, PINK).save('art/ws-active.png')
pchip(48, 24, '#e98bb4', shine=False).save('art/ws-pressed.png')
pchip(48, 26, WHITE).save('art/pill.png')
pchip(48, 26, PLUM, ol=PLUM, shine=False).save('art/bubble.png')
heart(PAL['focused'], 2).save('art/heart-big.png')
im = big(6, 6); ell(ImageDraw.Draw(im), (0, 0, 6, 6), fill=hexc(MINT)); ell(ImageDraw.Draw(im), (0, 0, 6, 6), outline=hexc(PLUM), width=S); down(im).save('art/ws-dot.png')

# ---- wallpaper: pastel gradient, a dot grid, pixel hearts, clovers, sparkles ----
W, H = 1920, 1200
rnd = random.Random(39)
wall = vgrad(W, H, [(0, '#fbd3e5'), (0.55, '#e9d8f2'), (1, '#adcfdd')])
d = ImageDraw.Draw(wall)
for y in range(0, H, 40):
    for x in range(0, W, 40):
        d.rectangle([x, y, x + 1, y + 1], fill=(255, 255, 255, 255))
lay = Image.new('RGBA', (W, H))
def place(img, x, y):
    lay.alpha_composite(img, (int(x), int(y)))
hp = dict(heart=PINK, heart_ol=PLUM)
for _ in range(34):
    s = rnd.choice([3, 4, 5, 6, 8])
    hp2 = dict(heart=rnd.choice([PINK, WHITE, '#ffc1dc', SKY]), heart_ol=rnd.choice([PLUM, '#7a6690', WHITE]))
    place(heart(hp2, s), rnd.randint(0, W - 80), rnd.randint(0, H - 80))
def clover(cx, cy, r, col):
    c = Image.new('RGBA', (int(r * 5), int(r * 5))); dc = ImageDraw.Draw(c)
    o = r * 2.5
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        x, y = o + r * 0.8 * math.cos(a), o + r * 0.8 * math.sin(a)
        dc.ellipse([x - r, y - r, x + r, y + r], fill=hexc(col))
    dc.line([(o, o), (o + r * 1.4, o + r * 2.2)], fill=hexc(col), width=max(2, int(r / 3)))
    lay.alpha_composite(c, (int(cx - o), int(cy - o)))
for _ in range(12):
    clover(rnd.randint(40, W - 40), rnd.randint(40, H - 40), rnd.randint(14, 34), rnd.choice([MINT, '#8fd9bb']))
def sparkle(cx, cy, r, col):
    dd = ImageDraw.Draw(lay)
    dd.polygon([(cx, cy - r), (cx + r * 0.25, cy - r * 0.25), (cx + r, cy), (cx + r * 0.25, cy + r * 0.25),
                (cx, cy + r), (cx - r * 0.25, cy + r * 0.25), (cx - r, cy), (cx - r * 0.25, cy - r * 0.25)], fill=hexc(col))
for _ in range(40):
    sparkle(rnd.randint(0, W), rnd.randint(0, H), rnd.randint(6, 18), rnd.choice([WHITE, '#fff6c2', WHITE]))
wall.alpha_composite(lay)
wall.convert('RGB').save('art/desktop.jpg', quality=88)
print('sekai-pop art written')
