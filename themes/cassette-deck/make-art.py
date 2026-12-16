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
# Cassette Deck art: brushed aluminium and rosewood hi-fi chrome for Glo55,
# after the r/unixporn "early 2000s XFCE" cassette-deck rice. Run from the
# theme directory:  python3 make-art.py   (writes art/). Square, unshaped
# frames; the brushed metal and wood grain are baked noise and gradients.
import os
os.makedirs('art/focused', exist_ok=True)
os.makedirs('art/unfocused', exist_ok=True)
random.seed(4)

def brushed(w, h, top, bot, amp=5, seed=1):
    """Brushed aluminium: a vertical gradient with horizontal streaks."""
    rnd = random.Random(seed)
    g = vgrad(w, h, [(0, top), (1, bot)])
    px = g.load()
    rows = [rnd.uniform(-amp, amp) for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, gg, b, a = px[x, y]
            n = rows[y] + rnd.uniform(-1.5, 1.5)
            px[x, y] = (max(0, min(255, int(r + n))), max(0, min(255, int(gg + n))), max(0, min(255, int(b + n))), 255)
    return g

def wood(w, h, base, dark, seed=2):
    """Rosewood: vertical grain lines over a dark red-brown."""
    rnd = random.Random(seed)
    im = Image.new('RGBA', (w, h), hexc(base))
    px = im.load()
    cols = [rnd.random() for _ in range(w)]
    for x in range(w):
        for y in range(h):
            t = cols[x] * 0.6 + rnd.random() * 0.25
            px[x, y] = lerp(hexc(base), hexc(dark), t)
    return im

def rail(w, h, p):
    """A chrome rail: a horizontal gradient light in the middle."""
    im = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(im)
    cs = [p['rail0'], p['rail1'], p['rail2'], p['rail1'], p['rail0']]
    for x in range(w):
        t = x / max(1, w - 1) * (len(cs) - 1)
        i = min(int(t), len(cs) - 2)
        d.line([(x, 0), (x, h - 1)], fill=lerp(hexc(cs[i]), hexc(cs[i + 1]), t - i))
    return im

PAL = {
    'focused':   dict(al0='#e2e3e3', al1='#c2c5c7', edge='#4a4c4e', hi='#f6f7f7', wood='#5a2a29', woodd='#2e1413',
                      rail0='#8d9093', rail1='#bcbfc1', rail2='#eceded'),
    'unfocused': dict(al0='#c6c7c8', al1='#a8abad', edge='#5a5c5e', hi='#d8d9da', wood='#3e302f', woodd='#231b1b',
                      rail0='#7c7f82', rail1='#a0a3a5', rail2='#c4c6c7'),
}
FW, FH, TOP, BOT, SIDE = 96, 80, 26, 24, 14

def frame(p, rolled=False):
    h = TOP if rolled else FH
    im = Image.new('RGBA', (FW, h), hexc(p['edge']))
    if not rolled:
        for x0 in (1, FW - SIDE + 1):            # wood strips with a rail on the inner side
            im.alpha_composite(wood(SIDE - 6, h - TOP - BOT, p['wood'], p['woodd'], seed=x0), (x0 if x0 == 1 else x0 + 4, TOP))
        im.alpha_composite(rail(4, h - TOP - BOT, p), (SIDE - 5, TOP))
        im.alpha_composite(rail(4, h - TOP - BOT, p), (FW - SIDE + 1, TOP))
        bot = brushed(FW - 2, BOT - 1, p['al0'], p['al1'], seed=7)
        ImageDraw.Draw(bot).line([(0, 0), (FW - 3, 0)], fill=hexc(p['hi']))
        im.alpha_composite(bot, (1, h - BOT))
        d = ImageDraw.Draw(im)
        d.rectangle([SIDE - 1, TOP - 1, FW - SIDE, h - BOT], outline=hexc('#141210'))   # recess round the client
    top = brushed(FW - 2, TOP - (1 if rolled else 1) - (1 if rolled else 0), p['al0'], p['al1'], seed=3)
    ImageDraw.Draw(top).line([(0, 0), (FW - 3, 0)], fill=hexc(p['hi']))
    im.alpha_composite(top, (1, 1))
    return im

def key(kind, col, state):
    # a transport key: the glyph printed on the faceplate above a steel key cap
    w, h = 24, 19
    p = PAL[col]
    im = big(w, h); d = ImageDraw.Draw(im)
    ink = hexc('#26282a') if col == 'focused' else hexc('#5e6163')
    gy = 1.2
    if kind == 'collapse':      # rewind
        for x0 in (7, 11.5):
            d.polygon([((x0 + 4.5) * S, gy * S), ((x0 + 4.5) * S, (gy + 5) * S), (x0 * S, (gy + 2.5) * S)], fill=ink)
    elif kind == 'fullscreen':  # fast-forward
        for x0 in (7.5, 12):
            d.polygon([(x0 * S, gy * S), (x0 * S, (gy + 5) * S), ((x0 + 4.5) * S, (gy + 2.5) * S)], fill=ink)
    else:                       # stop
        d.rectangle([9.5 * S, gy * S, 14.5 * S, (gy + 5) * S], fill=ink)
    dy = 1 if state == 'pressed' else 0
    rr(d, (0.5, 8 + dy, w - 0.5, h), 1.5, fill=hexc('#2a2b2c'))
    capc = {'idle': ('#f0f1f1', '#a6a9ab'), 'hover': ('#ffffff', '#c3c6c8'), 'pressed': ('#c9cbcc', '#8e9193')}[state]
    if col == 'unfocused':
        capc = ('#d2d3d4', '#9a9da0')
    cap = vgrad(w * S, h * S, [(0, capc[0]), (1, capc[1])])
    m = big(w, h).convert('L'); rr(ImageDraw.Draw(m), (1.5, 9 + dy, w - 1.5, h - 1.5 + dy * 0.5), 1, fill=255)
    cap = cap.crop((0, 0, w * S, h * S)); cap.putalpha(m)
    im.alpha_composite(cap)
    line(d, [(2.5, 10 + dy), (w - 2.5, 10 + dy)], 0.8, hexc('#ffffff', 200))
    return down(im)

for col, p in PAL.items():
    frame(p).save(f'art/{col}/frame.png')
    frame(p, rolled=True).save(f'art/{col}/bar.png')
    for k in ('collapse', 'fullscreen', 'close'):
        key(k, col, 'idle').save(f'art/{col}/btn-{k}.png')
for k in ('collapse', 'fullscreen', 'close'):
    key(k, 'focused', 'hover').save(f'art/btn-{k}-hover.png')
    key(k, 'focused', 'pressed').save(f'art/btn-{k}-pressed.png')

# bottom-strip hardware: a headphone jack, a counter window, a knob, a slider, LEDs
def jack(col):
    im = big(18, 18); d = ImageDraw.Draw(im)
    ell(d, (0, 0, 18, 18), fill=hexc('#2a2b2c'))
    ell(d, (1.5, 1.5, 16.5, 16.5), fill=hexc('#d9dadb' if col == 'focused' else '#b4b6b8'))
    ell(d, (4, 4, 14, 14), fill=hexc('#6b6e70'))
    ell(d, (6, 6, 12, 12), fill=hexc('#0e0e0e'))
    return down(im)
def phones(col):
    im = big(14, 14); d = ImageDraw.Draw(im)
    ink = hexc('#26282a' if col == 'focused' else '#5e6163')
    d.arc([2 * S, 1.5 * S, 12 * S, 12 * S], 180, 360, fill=ink, width=int(1.4 * S))
    rr(d, (1.5, 7, 4.5, 12.5), 1, fill=ink); rr(d, (9.5, 7, 12.5, 12.5), 1, fill=ink)
    return down(im)
def counter():
    im = big(44, 16); d = ImageDraw.Draw(im)
    rr(d, (0, 0, 44, 16), 1.5, fill=hexc('#5c5f61'))
    rr(d, (1, 1, 43, 15), 1, fill=hexc('#0d0d0d'))
    for x in (15, 29):
        line(d, [(x, 2), (x, 14)], 0.8, hexc('#3a3a3a'))
    return down(im)
def knob(col):
    im = big(10, 16); d = ImageDraw.Draw(im)
    rr(d, (0.5, 0.5, 9.5, 15.5), 2, fill=hexc('#1b1b1b'))
    rr(d, (2, 2, 8, 9), 1.5, fill=hexc('#3e4042'))
    return down(im)
def led(on):
    im = big(6, 6); d = ImageDraw.Draw(im)
    ell(d, (0, 0, 6, 6), fill=hexc('#2a1210'))
    ell(d, (1, 1, 5, 5), fill=hexc('#ff5a44' if on else '#5a2420'))
    if on:
        ell(d, (1.6, 1.4, 3.4, 3), fill=hexc('#ffd0c4'))
    return down(im)
for col in PAL:
    jack(col).save(f'art/{col}/jack.png')
    phones(col).save(f'art/{col}/phones.png')
    knob(col).save(f'art/{col}/knob.png')
counter().save('art/counter.png')
led(True).save('art/focused/led.png'); led(False).save('art/unfocused/led.png')

# ---- toolbar: an aluminium rail with keys and a green LCD clock ----
BAR_H = 24
strip = brushed(256, BAR_H, '#e4e5e5', '#bec1c3', seed=11)
d = ImageDraw.Draw(strip)
d.line([(0, 0), (255, 0)], fill=hexc('#fafafa'))
d.line([(0, BAR_H - 2), (255, BAR_H - 2)], fill=hexc('#8d9093'))
d.line([(0, BAR_H - 1), (255, BAR_H - 1)], fill=hexc('#4a4c4e'))
strip.save('art/strip.png')

def tkey(stops, edge, led_c=None, dy=0):
    w, h = 24, 18
    im = big(w, h); d = ImageDraw.Draw(im)
    rr(d, (0, 0, w, h), 2, fill=hexc(edge))
    g = vgrad(w * S, h * S, stops)
    m = big(w, h).convert('L'); rr(ImageDraw.Draw(m), (1, 1 + dy, w - 1, h - 1), 1.5, fill=255)
    g.putalpha(m); im.alpha_composite(g)
    line(d, [(2.5, 1.8 + dy), (w - 2.5, 1.8 + dy)], 0.8, hexc('#ffffff', 50))
    return down(im)
tkey([(0, '#3d3f41'), (1, '#1d1e1f')], '#0c0c0c').save('art/ws-idle.png')
tkey([(0, '#55585a'), (1, '#2c2d2e')], '#0c0c0c').save('art/ws-hover.png')
tkey([(0, '#1a1b1c'), (1, '#2a2b2c')], '#0c0c0c', dy=1).save('art/ws-active.png')
tkey([(0, '#121213'), (1, '#1e1f20')], '#000000', dy=1).save('art/ws-pressed.png')
led(True).save('art/ws-led.png')
im = big(4, 4); ell(ImageDraw.Draw(im), (0, 0, 4, 4), fill=hexc('#3dbb6a')); down(im).save('art/ws-dot.png')
def lcd(w, h):
    im = big(w, h); d = ImageDraw.Draw(im)
    rr(d, (0, 0, w, h), 2, fill=hexc('#6b6e70'))
    rr(d, (1, 1, w - 1, h - 1), 1.5, fill=hexc('#0b100c'))
    return down(im)
lcd(40, 18).save('art/lcd.png')

# ---- wallpaper: a whitewashed brick wall ----
W, H = 1920, 1200
rnd = random.Random(21)
wall = Image.new('RGBA', (W, H), hexc('#a9abab'))          # mortar
d = ImageDraw.Draw(wall)
bw, bh, m = 150, 56, 7
for row in range(H // bh + 2):
    off = (row % 2) * bw // 2
    for col in range(-1, W // bw + 2):
        x0 = col * bw + off + rnd.randint(-2, 2); y0 = row * bh + rnd.randint(-1, 1)
        v = rnd.randint(196, 222)
        c = (v, v + 1, v + 1, 255)
        d.rounded_rectangle([x0 + m // 2, y0 + m // 2, x0 + bw - m // 2, y0 + bh - m // 2], 4, fill=c)
# paint texture: blotches and grain
blot = Image.new('L', (W, H), 0); db = ImageDraw.Draw(blot)
for _ in range(1400):
    x, y, r = rnd.randint(0, W), rnd.randint(0, H), rnd.randint(3, 26)
    db.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill=rnd.randint(20, 70))
blot = blot.filter(ImageFilter.GaussianBlur(4))
shade = Image.new('RGBA', (W, H), (120, 124, 126, 255)); shade.putalpha(blot)
wall.alpha_composite(shade)
noise = Image.effect_noise((W, H), 40).convert('L').point(lambda v: int(abs(v - 128) * 0.5))
gr = Image.new('RGBA', (W, H), (60, 62, 64, 255)); gr.putalpha(noise)
wall.alpha_composite(gr)
# soft top-left light
lt = Image.new('L', (W, H), 0); ImageDraw.Draw(lt).ellipse([-W * 0.4, -H * 0.6, W * 0.9, H * 0.8], fill=60)
lt = lt.filter(ImageFilter.GaussianBlur(200))
wl = Image.new('RGBA', (W, H), (255, 255, 255, 255)); wl.putalpha(lt)
wall.alpha_composite(wl)
wall.convert('RGB').save('art/desktop.jpg', quality=86)
print('cassette-deck art written')
