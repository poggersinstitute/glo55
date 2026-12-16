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
# Hyper Aero art: glossy Y2K / Frutiger Aero chrome. Run from the theme
# directory:  python3 make-art.py   (writes art/). Gloss is baked gradients:
# Glo55 has no compositor, so nothing here is translucent on screen.
import os
os.makedirs('art/focused', exist_ok=True)
os.makedirs('art/unfocused', exist_ok=True)

PAL = {
    'focused':   dict(edge='#2761b6', hi='#f7fbff', mid='#cfe6f8', lo='#8fc3ec', base='#5da4dc', body='#5da4dc', inner='#2761b6'),
    'unfocused': dict(edge='#8a96a3', hi='#fbfcfd', mid='#e7ecf1', lo='#cdd6df', base='#b9c4cf', body='#c4ced8', inner='#8a96a3'),
}

def frame(p, rolled=False):
    # 9-slice source: 1px outline, a 29px glossy title band, 5px body all round
    w, h = 60, (30 if rolled else 60)
    im = Image.new('RGBA', (w, h), hexc(p['edge']))
    title_h = 29 if not rolled else 28
    g = vgrad(w - 2, title_h, [(0, p['hi']), (0.48, p['mid']), (0.52, p['lo']), (1, p['base'])])
    im.alpha_composite(g, (1, 1))
    if not rolled:
        body = Image.new('RGBA', (w - 2, h - 31), hexc(p['body']))
        im.alpha_composite(body, (1, 30))
        d = ImageDraw.Draw(im)
        d.rectangle([4, 29, w - 5, h - 5], outline=hexc(p['inner']))   # line round the client
        d.line([(1, 30), (w - 2, 30)], fill=hexc('#ffffff', 110))     # sheen under the title
    m = mask_rrect(w, h, 9, corners=(True, True, rolled, rolled))
    return apply_mask(im, m)

def orb(kind, col, state):
    # 18x18 glossy orb with a white glyph
    base = {'collapse': '#3f8fdc', 'fullscreen': '#2fae5e', 'close': '#e0453a'}[kind]
    if col == 'unfocused':
        base = '#a9b4bf'
    c = hexc(base)
    if state == 'hover':
        c = lerp(c, hexc('#ffffff'), 0.25)
    if state == 'pressed':
        c = lerp(c, hexc('#000000'), 0.3)
    n = 18
    im = big(n, n)
    d = ImageDraw.Draw(im)
    ell(d, (0, 0, n, n), fill=lerp(c, hexc('#000000'), 0.45))
    ell(d, (1, 1, n - 1, n - 1), fill=c)
    # bottom glow + top gloss
    ell(d, (3, 8, n - 3, n - 1), fill=lerp(c, hexc('#ffffff'), 0.35))
    ell(d, (3, 1.5, n - 3, 8.5), fill=lerp(c, hexc('#ffffff'), 0.7))
    w = hexc('#ffffff') if col == 'focused' else hexc('#f4f6f8')
    if kind == 'collapse':
        line(d, [(5.5, 10.5), (12.5, 10.5)], 2, w)
    elif kind == 'fullscreen':
        d.rectangle([5.5 * S, 5.5 * S, 12.5 * S, 12.5 * S], outline=w, width=int(1.8 * S))
    else:
        line(d, [(6, 6), (12, 12)], 2, w)
        line(d, [(12, 6), (6, 12)], 2, w)
    return down(im)

for col, p in PAL.items():
    frame(p).save(f'art/{col}/frame.png')
    frame(p, rolled=True).save(f'art/{col}/bar.png')
    for k in ('collapse', 'fullscreen', 'close'):
        orb(k, col, 'idle').save(f'art/{col}/btn-{k}.png')
for k in ('collapse', 'fullscreen', 'close'):
    orb(k, 'focused', 'hover').save(f'art/btn-{k}-hover.png')
    orb(k, 'focused', 'pressed').save(f'art/btn-{k}-pressed.png')

# ---- toolbar ----
BAR_H = 34
strip = vgrad(8, BAR_H, [(0, '#f6fafe'), (0.5, '#e6f0fa'), (0.5, '#dae8f5'), (1, '#cfe1f1')])
ImageDraw.Draw(strip).line([(0, BAR_H - 1), (7, BAR_H - 1)], fill=hexc('#8fb0cf'))
strip.save('art/strip.png')
STRIP_BG = (230, 240, 250, 255)

def capsule(w, h, stops, edge, glyph_bg=None):
    # glossy capsule on the strip colour (the toolbar is opaque, so corners are pre-composited)
    im = big(w, h)
    d = ImageDraw.Draw(im)
    rr(d, (0, 0, w, h), h / 2, fill=hexc(edge))
    inner = vgrad(w * S, h * S, stops)
    m = big(w, h).convert('L')
    rr(ImageDraw.Draw(m), (1, 1, w - 1, h - 1), h / 2 - 1, fill=255)
    inner.putalpha(m)
    im.alpha_composite(inner)
    # top gloss
    gl = big(w, h)
    rr(ImageDraw.Draw(gl), (3, 1.5, w - 3, h / 2), h / 4, fill=(255, 255, 255, 120))
    im.alpha_composite(gl)
    out = down(im)
    bg = vgrad(w, h, [(0, '#eef5fc'), (1, '#dce9f5')])
    bg.alpha_composite(out)
    return bg

GLOSS_BLUE = [(0, '#8cc6f2'), (0.5, '#4f9be0'), (0.5, '#2f7fd0'), (1, '#4aa0e6')]
capsule(48, 26, GLOSS_BLUE, '#1f4f9a').save('art/pill-blue.png')
capsule(48, 26, [(0, '#ffffff'), (0.5, '#eef4fa'), (0.5, '#dfe8f1'), (1, '#eef4fa')], '#9cb5cd').save('art/pill-glass.png')
capsule(48, 22, [(0, '#ffffff'), (0.5, '#f2f6fa'), (0.5, '#e2eaf2'), (1, '#f0f5fa')], '#a8bccf').save('art/ws-idle.png')
capsule(48, 22, [(0, '#ffffff'), (0.5, '#e8f4fd'), (0.5, '#cfe8fb'), (1, '#e4f2fd')], '#5da4dc').save('art/ws-hover.png')
capsule(48, 22, GLOSS_BLUE, '#1f4f9a').save('art/ws-active.png')
capsule(48, 22, [(0, '#5d9fdc'), (0.5, '#2f7fd0'), (0.5, '#2361ad'), (1, '#2f7fd0')], '#173d78').save('art/ws-pressed.png')
# the occupied mark: a small aqua bead
im = big(6, 6); ell(ImageDraw.Draw(im), (0, 0, 6, 6), fill=hexc('#2fae5e')); down(im).save('art/ws-dot.png')

# ---- wallpaper: sky, bubbles, glossy swooshes, a grass hill ----
W, H = 1920, 1200
random.seed(5)
wall = vgrad(W, H, [(0, '#1d58b0'), (0.45, '#5da4dc'), (0.72, '#bfe3f7'), (1, '#e8f6fd')])
lay = Image.new('RGBA', (W, H))
d = ImageDraw.Draw(lay)
for _ in range(10):  # soft clouds (wallpaper only, so blur is fine here)
    cx, cy, r = random.randint(0, W), random.randint(380, 820), random.randint(80, 220)
    for k in range(5):
        dx = random.randint(-r, r); dy = random.randint(-r // 3, r // 3)
        d.ellipse([cx + dx - r, cy + dy - r // 2, cx + dx + r, cy + dy + r // 2], fill=(255, 255, 255, 90))
lay = lay.filter(ImageFilter.GaussianBlur(30))
wall.alpha_composite(lay)
# glossy swooshes
sw = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(sw)
for i, (y0, amp, a, wdt) in enumerate([(820, 160, 150, 26), (860, 120, 90, 14), (780, 200, 70, 50)]):
    pts = [(x, y0 - amp * math.sin(x / W * math.pi * 1.2 + i)) for x in range(-20, W + 40, 20)]
    d.line(pts, fill=(255, 255, 255, a), width=wdt, joint='curve')
sw = sw.filter(ImageFilter.GaussianBlur(2))
wall.alpha_composite(sw)
# hill
hill = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(hill)
d.ellipse([-600, 930, W + 700, 2100], fill=hexc('#46a83a'))
d.ellipse([-300, 980, W + 300, 2200], fill=hexc('#5cc04a'))
hill = hill.filter(ImageFilter.GaussianBlur(1.5))
g = vgrad(W, H, [(0, '#9be36f'), (0.86, '#7ed35c'), (1, '#2f8f2f')]); g.putalpha(hill.getchannel('A'))
wall.alpha_composite(g)
# bubbles
bub = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(bub)
for _ in range(26):
    r = random.randint(14, 70); x = random.randint(0, W); y = random.randint(120, 900)
    d.ellipse([x - r, y - r, x + r, y + r], outline=(255, 255, 255, 170), width=max(2, r // 12))
    d.ellipse([x - r * 0.6, y - r * 0.75, x + r * 0.1, y - r * 0.25], fill=(255, 255, 255, 140))
wall.alpha_composite(bub.filter(ImageFilter.GaussianBlur(0.8)))
wall.convert('RGB').save('art/desktop.jpg', quality=88)
print('hyper-aero art written')
