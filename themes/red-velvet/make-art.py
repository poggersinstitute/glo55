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
# Red Velvet art: original gothic ironwork for Glo55. Run from the theme
# directory:  python3 make-art.py   (writes art/). Everything here is drawn
# procedurally (no traced or copied ornament): iron plates, pointed-arch
# crests, corner finials, faceted gem buttons and a tracery wallpaper.
import os
os.makedirs('art/focused', exist_ok=True)
os.makedirs('art/unfocused', exist_ok=True)

PAL = {
    'focused':   dict(hi='#5a3b41', top='#3a2529', mid='#221518', lo='#140b0d', edge='#050304',
                      line='#9a1424', brass='#a88a5c', stud='#c9a96e', border='#1d1215', blood='#7a0f1c'),
    'unfocused': dict(hi='#4a4547', top='#302c2d', mid='#1f1c1d', lo='#151314', edge='#050505',
                      line='#3e3436', brass='#625a50', stud='#77706a', border='#1a1819', blood='#352d2f'),
}
FW, FH, CREST = 64, 64, 6          # frame source; the title plate starts 6px down
PLATE = 28                          # plate height: insets top = CREST + PLATE = 34

def finial(d, x, p):
    # a small pointed iron finial rising from the plate at x (centre), 1-bit friendly
    pts = [(x - 3.5, CREST + 1), (x, 0), (x + 3.5, CREST + 1)]
    d.polygon([(a * S, b * S) for a, b in pts], fill=hexc(p['edge']))
    pts = [(x - 2, CREST + 1), (x, 1.6), (x + 2, CREST + 1)]
    d.polygon([(a * S, b * S) for a, b in pts], fill=hexc(p['brass']))

def plate(w, p, h=PLATE):
    im = vgrad(w, h, [(0, p['hi']), (0.12, p['top']), (0.6, p['mid']), (1, p['lo'])])
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w - 1, h - 1], outline=hexc(p['edge']))
    d.line([(1, 1), (w - 2, 1)], fill=hexc(p['brass'], 150))
    d.line([(1, h - 3), (w - 2, h - 3)], fill=hexc(p['brass'], 120))
    d.line([(1, h - 2), (w - 2, h - 2)], fill=hexc(p['line']))
    return im

def stud(im, cx, cy, p, r=2.6):
    s = big(im.size[0], im.size[1]); d = ImageDraw.Draw(s)
    ell(d, (cx - r - 0.8, cy - r - 0.8, cx + r + 0.8, cy + r + 0.8), fill=hexc(p['edge']))
    ell(d, (cx - r, cy - r, cx + r, cy + r), fill=hexc(p['brass']))
    ell(d, (cx - r * 0.6, cy - r * 0.8, cx + r * 0.2, cy - r * 0.05), fill=hexc(p['stud']))
    im.alpha_composite(down(s))

def frame(p, rolled=False):
    h = CREST + PLATE if rolled else FH
    im = Image.new('RGBA', (FW, h), (0, 0, 0, 0))
    if not rolled:
        body = Image.new('RGBA', (FW, h - CREST - PLATE), hexc(p['border']))
        d = ImageDraw.Draw(body)
        bw, bh = body.size
        d.rectangle([0, 0, bw - 1, bh - 1], outline=hexc(p['edge']))
        d.line([(1, 0), (1, bh - 2)], fill=hexc(p['brass'], 90))
        d.rectangle([6, -1, bw - 7, bh - 7], outline=hexc(p['blood']))     # line round the client
        im.alpha_composite(body, (0, CREST + PLATE))
    im.alpha_composite(plate(FW, p), (0, CREST))
    fin = big(FW, h); d = ImageDraw.Draw(fin)
    finial(d, 7, p); finial(d, FW - 7, p)
    im.alpha_composite(down(fin))
    stud(im, 7, CREST + PLATE / 2, p); stud(im, FW - 7, CREST + PLATE / 2, p)
    return harden(im)

def crest(p):
    # a pointed (two-centred) arch rising above the plate with a gem in it
    w, h = 28, 16
    im = big(w, h); d = ImageDraw.Draw(im)
    def arch(inset, col):
        pts = []
        cx, base = w / 2, h
        # a two-centred (equilateral) arch: each side is an arc centred on the
        # opposite foot, squashed to fit, so the apex is a true point
        L, R, apex = inset, w - inset, inset * 0.9
        r = R - L
        for i in range(31):
            x = L + (cx - L) * i / 30
            y = base - (base - apex) * math.sqrt(max(0, r * r - (x - R) ** 2)) / (0.866 * r)
            pts.append((x, y))
        pts += [(2 * cx - x, y) for x, y in reversed(pts)]
        d.polygon([(x * S, y * S) for x, y in pts], fill=col)
    arch(0, hexc(p['edge']))
    arch(1.5, hexc(p['brass']))
    arch(3, hexc(p['top']))
    ell(d, (w / 2 - 3.5, 6, w / 2 + 3.5, 13), fill=hexc(p['edge']))
    ell(d, (w / 2 - 2.6, 6.9, w / 2 + 2.6, 12.1), fill=hexc(p['line']))
    ell(d, (w / 2 - 1.8, 7.4, w / 2 + 0.4, 9.4), fill=lerp(hexc(p['line']), hexc('#ffffff'), 0.55))
    return harden(down(im))

GEMS = {'collapse': '#6a2c8a', 'fullscreen': '#a9adb8', 'close': '#b0102a'}

def gem(kind, col, state):
    # a faceted cabochon in a brass collet, 16x16, with a small engraved glyph
    n = 16
    c = hexc(GEMS[kind]) if col == 'focused' else hexc('#5d5759')
    if state == 'hover':
        c = lerp(c, hexc('#ffffff'), 0.28)
    if state == 'pressed':
        c = lerp(c, hexc('#000000'), 0.4)
    p = PAL[col]
    im = big(n, n); d = ImageDraw.Draw(im)
    ell(d, (0, 0, n, n), fill=hexc(p['edge']))
    ell(d, (1, 1, n - 1, n - 1), fill=hexc(p['brass']) if state != 'hover' else hexc(p['stud']))
    ell(d, (2.6, 2.6, n - 2.6, n - 2.6), fill=lerp(c, hexc('#000000'), 0.35))
    # facets: an octagon table and a highlight
    cx = cy = n / 2
    oct_ = [(cx + 4.2 * math.cos(math.pi / 8 + k * math.pi / 4), cy + 4.2 * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]
    d.polygon([(x * S, y * S) for x, y in oct_], fill=c)
    d.polygon([(x * S, y * S) for x, y in [(cx - 3.4, cy - 1.8), (cx - 1, cy - 3.8), (cx + 0.6, cy - 2.6), (cx - 2.2, cy - 0.4)]],
              fill=lerp(c, hexc('#ffffff'), 0.6))
    g = lerp(c, hexc('#000000'), 0.6) if kind == 'fullscreen' and col == 'focused' else hexc('#f1e6cf', 235)
    if kind == 'collapse':
        line(d, [(5.6, 9.6), (10.4, 9.6)], 1.4, g)
    elif kind == 'fullscreen':
        d.rectangle([5.8 * S, 5.8 * S, 10.2 * S, 10.2 * S], outline=g, width=int(1.3 * S))
    else:
        line(d, [(6, 6), (10, 10)], 1.4, g); line(d, [(10, 6), (6, 10)], 1.4, g)
    return down(im)

for col, p in PAL.items():
    frame(p).save(f'art/{col}/frame.png')
    frame(p, rolled=True).save(f'art/{col}/bar.png')
    crest(p).save(f'art/{col}/crest.png')
    for k in GEMS:
        gem(k, col, 'idle').save(f'art/{col}/btn-{k}.png')
for k in GEMS:
    gem(k, 'focused', 'hover').save(f'art/btn-{k}-hover.png')
    gem(k, 'focused', 'pressed').save(f'art/btn-{k}-pressed.png')

# ---- toolbar: an iron lintel with blood-red trim ----
BAR_H = 36
strip = vgrad(8, BAR_H, [(0, '#3a2529'), (0.15, '#24171a'), (0.85, '#130b0d'), (1, '#0b0607')])
d = ImageDraw.Draw(strip)
d.line([(0, 0), (7, 0)], fill=hexc('#6b4a50'))
d.line([(0, BAR_H - 3), (7, BAR_H - 3)], fill=hexc('#a88a5c', 140))
d.line([(0, BAR_H - 2), (7, BAR_H - 2)], fill=hexc('#9a1424'))
d.line([(0, BAR_H - 1), (7, BAR_H - 1)], fill=hexc('#000000'))
strip.save('art/strip.png')

def chamfer_plate(w, h, stops, edge, trim, c=5):
    # an iron plate with clipped (chamfered) corners and a brass rim, AA edges
    im = big(w, h); d = ImageDraw.Draw(im)
    def poly(i, fill):
        pts = [(c + i, i), (w - c - i, i), (w - i, c + i), (w - i, h - c - i), (w - c - i, h - i), (c + i, h - i), (i, h - c - i), (i, c + i)]
        d.polygon([(x * S, y * S) for x, y in pts], fill=fill)
    poly(0, hexc(edge)); poly(1, hexc(trim))
    m = big(w, h).convert('L'); dm = ImageDraw.Draw(m)
    pts = [(c + 2, 2), (w - c - 2, 2), (w - 2, c + 2), (w - 2, h - c - 2), (w - c - 2, h - 2), (c + 2, h - 2), (2, h - c - 2), (2, c + 2)]
    dm.polygon([(x * S, y * S) for x, y in pts], fill=255)
    g = vgrad(w * S, h * S, stops); g.putalpha(m)
    im.alpha_composite(g)
    return down(im)

IRON = [(0, '#2a1b1e'), (1, '#0d0809')]
chamfer_plate(40, 28, IRON, '#000000', '#7d6646').save('art/plate.png')
chamfer_plate(40, 24, [(0, '#2c1d20'), (1, '#140c0e')], '#000000', '#4d3c2c').save('art/ws-idle.png')
chamfer_plate(40, 24, [(0, '#3d2328'), (1, '#1d0f12')], '#000000', '#a88a5c').save('art/ws-hover.png')
chamfer_plate(40, 24, [(0, '#b51a2e'), (0.5, '#86101f'), (1, '#4e0812')], '#000000', '#c9a96e').save('art/ws-active.png')
chamfer_plate(40, 24, [(0, '#4e0812'), (1, '#86101f')], '#000000', '#7d6646').save('art/ws-pressed.png')
im = big(6, 6); d = ImageDraw.Draw(im)
d.polygon([(3 * S, 0), (6 * S, 3 * S), (3 * S, 6 * S), (0, 3 * S)], fill=hexc('#c4162e'))   # a tiny ruby lozenge
down(im).save('art/ws-dot.png')

# ---- wallpaper: crimson dark with a tracery lattice of pointed arches ----
W, H = 1920, 1200
random.seed(13)
wall = vgrad(W, H, [(0, '#1a0709'), (0.5, '#2a0b10'), (1, '#120506')])
# a glow behind a central rose window
glow = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(glow)
d.ellipse([W / 2 - 520, H / 2 - 520, W / 2 + 520, H / 2 + 520], fill=(150, 20, 36, 120))
wall.alpha_composite(glow.filter(ImageFilter.GaussianBlur(160)))
tr = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(tr)
IRONC = (8, 3, 4, 255); LINE = (96, 20, 30, 255)
def lancet(x0, x1, ybase, ytop, wdt, col):
    cx = (x0 + x1) / 2; pts = []
    for i in range(25):
        t = i / 24
        pts.append((x0 + (cx - x0) * t, ybase - (ybase - ytop) * (1 - (1 - t) ** 2.2)))
    pts += [(2 * cx - x, y) for x, y in reversed(pts)]
    d.line(pts, fill=col, width=wdt, joint='curve')
    d.line([(x0, ybase), (x0, H + 10)], fill=col, width=wdt)
    d.line([(x1, ybase), (x1, H + 10)], fill=col, width=wdt)
# a colonnade of tall lancets across the wall, with paired lights inside
bay = 240
for i in range(-1, W // bay + 2):
    x0 = i * bay + 20; x1 = x0 + bay - 40
    lancet(x0, x1, 420, 110, 9, LINE)
    m = (x0 + x1) / 2
    lancet(x0 + 18, m - 6, 520, 300, 4, (70, 14, 22, 255))
    lancet(m + 6, x1 - 18, 520, 300, 4, (70, 14, 22, 255))
    d.ellipse([m - 26, 210, m + 26, 262], outline=(70, 14, 22, 255), width=4)           # oculus
    for k in range(4):                                                                     # quatrefoil
        a = k * math.pi / 2; ox, oy = m + 12 * math.cos(a), 236 + 12 * math.sin(a)
        d.ellipse([ox - 9, oy - 9, ox + 9, oy + 9], outline=(60, 12, 19, 255), width=3)
# the rose window
cx, cy, R = W / 2, H / 2 + 40, 300
d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(18, 4, 6, 255), outline=LINE, width=12)
for k in range(16):
    a = k * math.pi / 8
    d.line([(cx + 40 * math.cos(a), cy + 40 * math.sin(a)), (cx + (R - 8) * math.cos(a), cy + (R - 8) * math.sin(a))], fill=LINE, width=6)
    ox, oy = cx + (R - 70) * math.cos(a + math.pi / 16), cy + (R - 70) * math.sin(a + math.pi / 16)
    d.ellipse([ox - 30, oy - 30, ox + 30, oy + 30], outline=(120, 22, 34, 255), width=4)
    d.ellipse([ox - 11, oy - 11, ox + 11, oy + 11], fill=(150, 18, 34, 255))
for rr_, wdt in [(150, 6), (40, 8)]:
    d.ellipse([cx - rr_, cy - rr_, cx + rr_, cy + rr_], outline=LINE, width=wdt)
d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], fill=(176, 20, 42, 255))
wall.alpha_composite(tr.filter(ImageFilter.GaussianBlur(0.7)))
# vignette
vig = Image.new('L', (W, H), 0); d = ImageDraw.Draw(vig)
d.ellipse([-W * 0.15, -H * 0.2, W * 1.15, H * 1.2], fill=255)
vig = vig.filter(ImageFilter.GaussianBlur(220))
dark = Image.new('RGBA', (W, H), (0, 0, 0, 255)); dark.putalpha(vig.point(lambda v: int((255 - v) * 0.85)))
wall.alpha_composite(dark)
# fine grain
noise = Image.effect_noise((W, H), 18).convert('L').point(lambda v: int(abs(v - 128) * 0.35))
gr = Image.new('RGBA', (W, H), (0, 0, 0, 255)); gr.putalpha(noise)
wall.alpha_composite(gr)
wall.convert('RGB').save('art/desktop.jpg', quality=88)
print('red-velvet art written')
