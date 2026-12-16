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
# Moss art: Everforest-toned soft chrome for Glo55. Run from the theme
# directory:  python3 make-art.py   (writes art/). Rounded frames are hard
# 1-bit SHAPE cuts; the toolbar pills are anti-aliased (Glo55 alpha-blends
# toolbar images onto the strip).
import os
os.makedirs('art/focused', exist_ok=True)
os.makedirs('art/unfocused', exist_ok=True)
BG_DIM, BG0, BG1, BG2, BG3 = '#232a2e', '#2d353b', '#343f44', '#3d484d', '#475258'
FG, GREY, GREEN, AQUA, BLUE, YELLOW, RED = '#d3c6aa', '#859289', '#a7c080', '#83c092', '#7fbbb3', '#dbbc7f', '#e67e80'
FW, FH, TOP, R = 40, 48, 28, 10

PAL = {
    'focused':   dict(ring=GREEN, ring2=GREEN, bar=BG1, body=BG0, line=BG3),
    'unfocused': dict(ring=BG3, ring2=BG0, bar=BG0, body=BG0, line=BG1),
}

def frame(p, rolled=False):
    h = TOP if rolled else FH
    im = Image.new('RGBA', (FW, h), hexc(p['ring']))
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, FW - 2, h - 2], fill=hexc(p['ring2']))
    d.rectangle([2, 2, FW - 3, h - 3], fill=hexc(p['body']))
    d.rectangle([2, 2, FW - 3, (h - 3) if rolled else TOP - 2], fill=hexc(p['bar']))
    if not rolled:
        d.line([(2, TOP - 1), (FW - 3, TOP - 1)], fill=hexc(p['line']))
    m = mask_rrect(FW, h, R)
    out = apply_mask(im, m)
    # paint the curved part of the ring so the outline follows the corner
    edge = big(FW, h); de = ImageDraw.Draw(edge)
    rr(de, (0, 0, FW, h), R, outline=hexc(p['ring']), width=S)
    rr(de, (1, 1, FW - 1, h - 1), R - 1, outline=hexc(p['ring2']), width=S)
    e = harden(down(edge), 110)
    out.alpha_composite(e)
    return apply_mask(out, m)

def dot(kind, col, state):
    n = 12
    c = {'collapse': YELLOW, 'fullscreen': GREEN, 'close': RED}[kind]
    c = hexc(c) if col == 'focused' else hexc(BG3)
    if state == 'hover':
        c = lerp(c, hexc('#ffffff'), 0.15)
    if state == 'pressed':
        c = lerp(c, hexc('#000000'), 0.25)
    im = big(n, n); d = ImageDraw.Draw(im)
    ell(d, (0, 0, n, n), fill=c)
    if state in ('hover', 'pressed'):
        g = hexc(BG0)
        if kind == 'collapse':
            line(d, [(3.5, 6), (8.5, 6)], 1.5, g)
        elif kind == 'fullscreen':
            line(d, [(4, 4), (8, 4), (8, 8)], 1.4, g); line(d, [(8, 4), (4, 8)], 1.4, g)
        else:
            line(d, [(4, 4), (8, 8)], 1.5, g); line(d, [(8, 4), (4, 8)], 1.5, g)
    return down(im)

for col, p in PAL.items():
    frame(p).save(f'art/{col}/frame.png')
    frame(p, rolled=True).save(f'art/{col}/bar.png')
    for k in ('collapse', 'fullscreen', 'close'):
        dot(k, col, 'idle').save(f'art/{col}/btn-{k}.png')
for k in ('collapse', 'fullscreen', 'close'):
    dot(k, 'focused', 'hover').save(f'art/btn-{k}-hover.png')
    dot(k, 'focused', 'pressed').save(f'art/btn-{k}-pressed.png')

def pill(w, h, fill, outline=None):
    im = big(w, h); d = ImageDraw.Draw(im)
    if outline:
        rr(d, (0, 0, w, h), h / 2, fill=hexc(outline))
        rr(d, (1, 1, w - 1, h - 1), h / 2 - 1, fill=hexc(fill))
    else:
        rr(d, (0, 0, w, h), h / 2, fill=hexc(fill))
    return down(im)
pill(40, 24, BG0, BG2).save('art/pill.png')
pill(40, 24, BG1).save('art/ws-idle.png')
pill(40, 24, BG2).save('art/ws-hover.png')
pill(40, 24, GREEN).save('art/ws-active.png')
pill(40, 24, AQUA).save('art/ws-pressed.png')
im = big(5, 5); ell(ImageDraw.Draw(im), (0, 0, 5, 5), fill=hexc(GREEN)); down(im).save('art/ws-dot.png')

# ---- wallpaper: misty layered pines ----
W, H = 1920, 1200
rnd = random.Random(3)
wall = vgrad(W, H, [(0, '#3a4a48'), (0.45, '#55665e'), (0.62, '#7f9183'), (1, '#2d353b')])
def ridge(y0, amp, col, fog, seed):
    r = random.Random(seed)
    lay = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(lay)
    x = -40
    while x < W + 40:
        hgt = r.uniform(0.5, 1.0) * amp; wdt = hgt * r.uniform(0.32, 0.42)
        base = y0 + r.uniform(-12, 12)
        # a pine: stacked triangles
        for k in range(4):
            t = k / 4
            d.polygon([(x - wdt * (1 - t * 0.55), base - hgt * t * 0.9), (x + wdt * (1 - t * 0.55), base - hgt * t * 0.9),
                       (x, base - hgt * (t * 0.9 + 0.32))], fill=hexc(col))
        d.rectangle([x - wdt, base, x + wdt, H], fill=hexc(col))
        x += wdt * r.uniform(0.9, 1.5)
    d.rectangle([0, y0 + 8, W, H], fill=hexc(col))
    wall.alpha_composite(lay)
    f = Image.new('RGBA', (W, H)); fd = ImageDraw.Draw(f)
    for y in range(int(y0 - amp * 0.3), H):
        a = max(0, min(255, int(fog * (1 - abs(y - y0) / (amp * 0.8)))))
        fd.line([(0, y), (W, y)], fill=(200, 212, 196, a))
    wall.alpha_composite(f.filter(ImageFilter.GaussianBlur(20)))
ridge(640, 260, '#4f5f57', 70, 1)
ridge(780, 300, '#3f4c47', 60, 2)
ridge(930, 360, '#2f3a39', 45, 3)
ridge(1090, 420, '#232a2e', 0, 4)
wall.convert('RGB').save('art/desktop.jpg', quality=88)
print('moss art written')
