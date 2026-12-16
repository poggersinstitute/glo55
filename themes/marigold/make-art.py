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
# Marigold art: flat browser-chrome pieces for Glo55, colours sampled from
# the flat mint / khaki / marigold browser in the r/unixporn "cassette
# futurism" KDE rice. Run from the theme directory:  python3 make-art.py
# Flat fills only: no gradients, no bevels, no shadows.
import os
os.makedirs('art/focused', exist_ok=True)
os.makedirs('art/unfocused', exist_ok=True)
MINT, KHAKI, MARIGOLD, SEAM, CREAM, CREAM2 = '#8cbeb2', '#cab982', '#f3b562', '#daa358', '#f0e8bd', '#e2dbb4'
TABTXT, CTRL, BOOK, ROSE, TEAL, PLUM, OLIVE = '#72807e', '#6f7978', '#655152', '#ba7f78', '#3f9b9b', '#44383e', '#c1b262'

def tab(fill, w=40, h=24, r=7):
    # a browser tab: rounded top corners, square bottom, flat
    im = big(w, h); d = ImageDraw.Draw(im)
    rr(d, (0, 0, w, h + r), r, fill=hexc(fill))
    return down(im)
tab(KHAKI).save('art/tab.png')
tab(KHAKI, h=22).save('art/ws-active.png')
tab('#a3cbc1', h=22).save('art/ws-hover.png')
tab('#b8a670', h=22).save('art/ws-pressed.png')

def icon(kind, ink, bg=None):
    n = 20
    im = big(n, n); d = ImageDraw.Draw(im)
    if bg:
        ell(d, (0, 0, n, n), fill=hexc(bg))
    c = hexc(ink)
    if kind == 'collapse':      # chevron down
        line(d, [(6, 8.5), (10, 12.5), (14, 8.5)], 1.6, c)
    elif kind == 'fullscreen':  # chevron up
        line(d, [(6, 12), (10, 8), (14, 12)], 1.6, c)
    else:                       # close
        line(d, [(6.5, 6.5), (13.5, 13.5)], 1.6, c); line(d, [(13.5, 6.5), (6.5, 13.5)], 1.6, c)
    return down(im)
for k in ('collapse', 'fullscreen', 'close'):
    # idle icons sit on a disc of the strip's own mint: invisible, but Glo55
    # hit-tests image buttons on their opaque pixels, so the disc is the target
    icon(k, CTRL, MINT).save(f'art/focused/btn-{k}.png')
    icon(k, '#7d8b89', MINT).save(f'art/unfocused/btn-{k}.png')
    icon(k, PLUM, '#a8d0c6' if k != 'close' else '#e7a19a').save(f'art/btn-{k}-hover.png')
    icon(k, '#ffffff', '#6f9c91' if k != 'close' else ROSE).save(f'art/btn-{k}-pressed.png')

def pill(w, h, fill):
    im = big(w, h); rr(ImageDraw.Draw(im), (0, 0, w, h), h / 2, fill=hexc(fill)); return down(im)
pill(40, 20, CREAM).save('art/pill.png')
im = big(6, 6); ell(ImageDraw.Draw(im), (0, 0, 6, 6), fill=hexc(MARIGOLD)); down(im).save('art/ws-dot.png')
im = big(8, 8); ell(ImageDraw.Draw(im), (0, 0, 8, 8), fill=hexc(TEAL)); ell(ImageDraw.Draw(im), (2.5, 2.5, 5.5, 5.5), fill=hexc(CREAM)); down(im).save('art/favicon.png')

# ---- wallpaper: a flat geometric landscape in the sampled palette ----
W, H = 1920, 1200
wall = Image.new('RGBA', (W, H), hexc(TEAL)); d = ImageDraw.Draw(wall)
d.rectangle([0, 0, W, 360], fill=hexc('#4aa7a3'))                    # flat sky bands
d.rectangle([0, 360, W, 620], fill=hexc('#5bb0a8'))
d.ellipse([1240, 240, 1600, 600], fill=hexc(MARIGOLD))               # sun
d.rectangle([1240, 470, 1600, 486], fill=hexc('#5bb0a8'))            # sun stripes
d.rectangle([1240, 510, 1600, 530], fill=hexc('#5bb0a8'))
d.rectangle([1240, 556, 1600, 580], fill=hexc('#5bb0a8'))
d.polygon([(-100, 900), (360, 420), (720, 820), (980, 560), (1420, 980), (-100, 980)], fill=hexc(ROSE))   # mesas
d.polygon([(860, 980), (1360, 520), (1700, 760), (2050, 600), (2050, 980)], fill=hexc('#a86f69'))
d.polygon([(330, 452), (360, 420), (392, 456), (372, 470), (350, 448)], fill=hexc(CREAM))
d.rectangle([0, 900, W, H], fill=hexc(MINT))                          # flat plain
d.polygon([(0, 1010), (W, 940), (W, H), (0, H)], fill=hexc(KHAKI))
d.polygon([(0, 1110), (W, 1060), (W, H), (0, H)], fill=hexc(PLUM))
for i, x in enumerate(range(80, W, 260)):                             # a road of marigold dashes
    d.polygon([(x, 1150 - i * 4), (x + 120, 1145 - i * 4), (x + 120, 1153 - i * 4), (x, 1158 - i * 4)], fill=hexc(MARIGOLD))
for x0, hgt in [(180, 220), (260, 300), (330, 180)]:                  # three flat towers
    d.rectangle([x0, 900 - hgt, x0 + 48, 900], fill=hexc(CREAM))
    d.rectangle([x0, 900 - hgt, x0 + 48, 900 - hgt + 14], fill=hexc(SEAM))
    for y in range(900 - hgt + 30, 890, 26):
        d.rectangle([x0 + 12, y, x0 + 36, y + 8], fill=hexc(TEAL))
wall.convert('RGB').save('art/desktop.png')
print('marigold art written')
